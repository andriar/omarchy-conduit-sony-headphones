import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Sony headphones for the bar: battery, noise control and the equalizer.
//
//   bar icon, left click  : open the popup
//   bar icon, right click : noise control off, and back to the mode you used last
//   popup                 : noise control (+ ambient level, focus on voice), equalizer preset and bands
//
// There is no daemon. Every read and write runs the `sonyeq` command for a moment
// (scripts/sony.sh), the same way sony-headphones-linux's own GNOME toggle does. The
// headset takes one control client at a time and sonyeq queues callers with a lock,
// so the widget, the app and your own `sonyeq` commands take turns.
Panel {
  id: root
  moduleName: "io.github.andriar.conduit-sony-headphones"
  ipcTarget: "io.github.andriar.conduit-sony-headphones"

  readonly property int refreshSec: Model.clampSetting(setting("refreshIntervalSec", 60), 10, 600, 60)
  readonly property int lowBatteryPercent: Model.clampSetting(setting("lowBatteryPercent", 15), 0, 50, 15)
  readonly property bool showBattery: setting("showBattery", true) !== false
  readonly property string sonyeqPath: String(setting("sonyeqPath", "")).trim()

  // The last answer from `sonyeq --json status`, as Model.parseStatus reads it.
  property var snap: Model.parseStatus("", 0)
  property bool loaded: false
  property string lastMode: "nc"
  property bool lowAlerted: false

  // What the user just asked for, shown until the headset's answer arrives (no flicker back).
  property var pending: ({})
  // Changes made while another one is still being written wait here, in order, newest per
  // control: [{ key, args }]. Moving the same band twice sends only the last value, but a
  // preset change and a level change are both sent.
  property var queue: []

  property string statusText: ""
  property bool busyNotice: false

  readonly property bool ready: snap.state === "ready"
  readonly property var nc: snap.ncasm
  readonly property var eqState: snap.eq

  readonly property string shownMode: pending.mode !== undefined ? pending.mode : (nc ? nc.mode : "off")
  readonly property int shownLevel: pending.level !== undefined ? pending.level : (nc ? nc.level : 10)
  readonly property bool shownVoice: pending.voice !== undefined ? pending.voice : (nc ? nc.voice : false)
  readonly property string shownPreset: pending.preset !== undefined ? pending.preset : (eqState ? eqState.preset : "")

  // True on a left or right bar. The percentage next to the icon does not fit in a 28 px wide bar, so it is
  // left out there (it stays in the tooltip).
  readonly property bool vertical: bar ? bar.vertical : false
  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Strings live in i18n/<language>.json and follow Setup > Language.
  readonly property string scriptsDir: String(Qt.resolvedUrl("scripts")).replace(/^file:\/\//, "")
  readonly property string i18nDir: String(Qt.resolvedUrl("i18n")).replace(/^qs:\/\//, "")
  Commons.Translations { id: strings; directory: root.i18nDir }

  readonly property string installCommand: "pipx install git+https://github.com/andriar/sony-headphones-linux"

  // ---- texts -----------------------------------------------------------------

  function modeLabel(mode) {
    if (mode === "nc") return strings.t("nc.nc")
    if (mode === "ambient") return strings.t("nc.ambient")
    return strings.t("nc.off")
  }

  function bandLabel(name) {
    return name === "clear-bass" ? strings.t("eq.clearBassShort") : Model.bandLabel(name)
  }

  function batteryText(b) {
    var text = Commons.I18n.formatNumber(b.percent) + "%"
    return b.charging ? strings.t("battery.charging") + " · " + text : text
  }

  // The bar tooltip draws plain text, so the headset's name needs no escaping there.
  readonly property string tip: {
    if (!root.loaded) return strings.t("bar.loading")
    if (snap.state === "missing") return strings.t("bar.missing")
    if (snap.state === "disconnected") return strings.t("bar.disconnected")
    if (!root.ready && snap.state !== "busy") return strings.t("bar.problem")
    var parts = [strings.t("title")]
    if (snap.name !== "") parts.push(snap.name)
    if (nc) parts.push(root.modeLabel(root.shownMode))
    if (snap.battery) parts.push(root.batteryText(snap.battery))
    return parts.join(" · ")
  }

  readonly property string stateTitle: {
    if (!root.loaded) return strings.t("state.loading")
    if (snap.state === "missing") return strings.t("state.missing.title")
    if (snap.state === "disconnected") return strings.t("state.disconnected.title")
    return strings.t("state.error.title")
  }

  readonly property string stateHint: {
    if (snap.state === "missing") return strings.t("state.missing.hint")
    if (snap.state === "disconnected") return strings.t("state.disconnected.hint")
    if (snap.state === "error" && snap.reason === "timeout") return strings.t("state.error.timeout")
    if (snap.state === "error" && snap.reason === "silent") return strings.t("state.error.silent")
    // sonyeq's own message, already cut to a safe length and drawn as plain text.
    return snap.error
  }

  // ---- reading ---------------------------------------------------------------

  // A refresh the person asked for turns the button; background polls turn nothing.
  property bool asked: false
  function refreshNow() { refresh(); asked = statusProc.running }

  function refresh() {
    if (!statusProc.running && !actionProc.running) statusProc.running = true
  }

  function notify(summary, body, critical) {
    Quickshell.execDetached(Model.notifyCommand(summary, body, critical))
  }

  function apply(s) {
    // Another program is using the headset: keep what is on screen and try again on the next tick.
    if (s.state === "busy" && root.loaded) {
      root.busyNotice = true
      return
    }
    root.busyNotice = false
    root.snap = s
    root.loaded = true
    root.pending = ({})
    if (s.state !== "ready") return
    if (s.ncasm) root.lastMode = Model.rememberMode(root.lastMode, s.ncasm.mode)
    var low = Model.lowBattery(s.battery, root.lowBatteryPercent, root.lowAlerted)
    root.lowAlerted = low.alerted
    if (low.notify) {
      root.notify(strings.t("notify.low.title"),
        strings.t("notify.low.body").arg(s.name !== "" ? s.name : strings.t("notify.low.fallbackName")).arg(s.battery.percent), false)
    }
  }

  Process {
    id: statusProc
    command: ["bash", root.scriptsDir + "/sony.sh", "--json", "status"]
    environment: ({ "SONYEQ_BIN": root.sonyeqPath })
    stdout: StdioCollector {
      id: statusOut
      waitForEnd: true
    }
    onExited: function(exitCode) { root.asked = false; root.apply(Model.parseStatus(statusOut.text, exitCode)) }
  }

  Timer {
    interval: root.refreshSec * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  // A fresh look every time the popup opens.
  onOpenedChanged: if (opened) {
    root.statusText = ""
    root.refresh()
  }

  // ---- writing ---------------------------------------------------------------

  function touch(change) {
    root.pending = Object.assign({}, root.pending, change)
  }

  function runAction(key, args) {
    if (!args) return
    root.statusText = ""
    if (actionProc.running) {
      root.queue = root.queue.filter(function(q) { return q.key !== key }).concat([{ key: key, args: args }])
      return
    }
    actionProc.command = ["bash", root.scriptsDir + "/sony.sh"].concat(args)
    actionProc.running = true
  }

  Process {
    id: actionProc
    environment: ({ "SONYEQ_BIN": root.sonyeqPath })
    stdout: StdioCollector {
      id: actionOut
      waitForEnd: true
    }
    stderr: StdioCollector {
      id: actionErr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        var msg = Model.errorMessage(actionOut.text, actionErr.text)
        root.statusText = msg !== "" ? strings.t("status.failed").arg(msg) : strings.t("status.failedNoReason")
        root.pending = ({})
        root.queue = []
      }
      if (root.queue.length > 0) {
        var next = root.queue[0]
        root.queue = root.queue.slice(1)
        root.runAction(next.key, next.args)
      } else {
        root.refresh()
      }
    }
  }

  function setMode(mode) {
    var args = Model.ancArgs(mode, null, null)
    if (!args) return
    root.touch({ mode: mode })
    root.runAction("mode", args)
  }

  function setLevel(level) {
    var args = Model.ancArgs(null, level, null)
    if (!args) return
    root.touch({ level: level })
    root.runAction("level", args)
  }

  function setVoice(on) {
    var args = Model.ancArgs(null, null, on)
    if (!args) return
    root.touch({ voice: on })
    root.runAction("voice", args)
  }

  function setPreset(name) {
    var args = Model.presetArgs(name)
    if (!args) return
    root.touch({ preset: name })
    root.runAction("preset", args)
  }

  // Moving a band writes the Custom preset, as the phone app does.
  function setBand(name, db) {
    var args = Model.bandArgs(name, db)
    if (!args) return
    var bands = Object.assign({}, root.pending.bands || {})
    bands[name] = db
    root.touch({ preset: "custom", bands: bands })
    root.runAction("band:" + name, args)
  }

  function shownDb(name, db) {
    var b = root.pending.bands
    return b !== undefined && b[name] !== undefined ? b[name] : db
  }

  // Right click. Without a headset to talk to, open the popup so the reason is visible.
  function quickToggle() {
    if (!root.ready || !root.nc) {
      root.open()
      return
    }
    root.setMode(Model.quickToggleTarget(root.shownMode, root.lastMode))
  }

  // ---- bar icon --------------------------------------------------------------

  ConduitBarIcon {
    id: button
    anchors.fill: parent
    bar: root.bar
    icon: Model.noiseActive(root.snap) ? "headphones-on" : "headphones-off"
    // On a vertical bar the percentage would not fit beside the icon; it stays in the tooltip.
    labelText: root.vertical ? "" : Model.barLabel(root.snap, root.showBattery)
    active: Model.noiseActive(root.snap)
    opacity: root.ready ? 1.0 : 0.5
    tooltipText: root.tip
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.quickToggle()
      else root.toggle()
    }
  }

  // ---- popup -----------------------------------------------------------------

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(392))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(640))

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      onCloseRequested: root.close()
      onMoveRequested: function(dx, dy) { if (blank.visible) blank.actionFocused = true }
      onActivateRequested: blank.activate()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(8)
        // One horizontal inset so titles, controls and text line up.
        property int inset: Style.space(10)

        // ================= header =================

        Item {
          width: parent.width
          height: Math.max(titleColumn.implicitHeight, refreshButton.implicitHeight) + Style.space(2)

          Column {
            id: titleColumn
            anchors.left: parent.left
            anchors.leftMargin: column.inset
            anchors.right: refreshButton.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              width: parent.width
              elide: Text.ElideRight
              text: strings.t("title")
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
            }

            Text {
              visible: root.ready && text !== ""
              textFormat: Text.PlainText
              width: parent.width
              elide: Text.ElideRight
              // Model name; the battery has its own gauge below.
              text: root.snap.name
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          ConduitIconButton {
            id: refreshButton
            anchors.right: parent.right
            anchors.rightMargin: column.inset - Style.space(4)
            anchors.verticalCenter: parent.verticalCenter
            icon: "refresh"
            tooltipText: strings.t("tip.refresh")
            foreground: root.foreground
            fontFamily: root.fontFamily
            busy: root.asked && statusProc.running
            onClicked: root.refreshNow()
          }
        }

        // Battery: dot numeral and gauge, with a word for charging or low.
        Item {
          visible: root.ready && root.snap.battery !== null && root.snap.battery !== undefined
          width: parent.width
          height: battery.implicitHeight + Style.space(4)

          ConduitBattery {
            id: battery
            x: column.inset
            percent: root.snap.battery ? root.snap.battery.percent : -1
            charging: root.snap.battery ? root.snap.battery.charging : false
            lowPercent: root.lowBatteryPercent
            foreground: root.foreground
            fontFamily: root.fontFamily
            accessibleText: root.snap.battery ? root.batteryText(root.snap.battery) : ""
          }

          Text {
            anchors.left: battery.right
            anchors.leftMargin: Style.space(16)
            anchors.verticalCenter: battery.verticalCenter
            textFormat: Text.PlainText
            text: root.snap.battery && root.snap.battery.charging ? strings.t("battery.charging")
              : (root.snap.battery && root.snap.battery.percent <= root.lowBatteryPercent ? strings.t("battery.low") : "")
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        // One line for what went wrong with the last change, or for a busy headset.
        Text {
          visible: root.statusText !== "" || root.busyNotice
          textFormat: Text.PlainText
          width: parent.width
          leftPadding: column.inset
          rightPadding: column.inset
          wrapMode: Text.WordWrap
          color: root.statusText !== "" ? root.urgent : root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          text: root.statusText !== "" ? root.statusText : strings.t("status.busy")
        }

        // ================= not ready =================

        Column {
          visible: !root.ready
          width: parent.width
          spacing: Style.space(6)

          ConduitEmptyState {
            id: blank
            width: parent.width
            kind: !root.loaded ? "loading" : root.snap.state === "error" ? "error" : "empty"
            icon: root.snap.state === "missing" ? "download" : root.snap.state === "disconnected" ? "unlink" : "warning"
            title: root.stateTitle
            hint: root.loaded ? root.stateHint : ""
            actionText: root.snap.state === "missing" ? "" : strings.t("state.retry")
            ambient: root.opened
            foreground: root.foreground
            fontFamily: root.fontFamily
            onAction: root.refreshNow()
          }

          // sonyeq is missing: the command to install it, one click to copy.
          Item {
            visible: root.snap.state === "missing"
            width: parent.width
            height: Math.max(commandText.implicitHeight, copyButton.implicitHeight) + Style.space(6)

            Text {
              id: commandText
              anchors.left: parent.left
              anchors.leftMargin: column.inset
              anchors.right: copyButton.left
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              wrapMode: Text.WrapAnywhere
              text: root.installCommand
              color: root.foreground
              font.family: "monospace"
              font.pixelSize: Style.font.bodySmall
            }

            ConduitIconButton {
              id: copyButton
              anchors.right: parent.right
              anchors.rightMargin: column.inset - Style.space(4)
              anchors.verticalCenter: parent.verticalCenter
              icon: "copy"
              tooltipText: strings.t("tip.copy")
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: Quickshell.execDetached(["wl-copy", root.installCommand])
            }
          }
        }

        // ================= noise control =================

        Column {
          visible: root.ready && root.nc !== null
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            width: parent.width
            leftPadding: column.inset
            text: strings.t("nc.title")
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          Item {
            width: parent.width
            height: modeGroup.implicitHeight

            ConduitSegmented {
              id: modeGroup
              x: column.inset
              foreground: root.foreground
              fontFamily: root.fontFamily
              options: [
                { value: "nc", label: strings.t("nc.nc") },
                { value: "ambient", label: strings.t("nc.ambient") },
                { value: "off", label: strings.t("nc.off") }
              ]
              value: root.shownMode
              onChanged: function(v) { root.setMode(v) }
            }
          }

          // Ambient sound only: how much outside sound comes through, and focus on voice.
          Column {
            visible: root.shownMode === "ambient"
            width: parent.width
            spacing: Style.space(6)

            Item {
              width: parent.width
              height: levelSlider.implicitHeight

              Text {
                id: levelLabel
                anchors.left: parent.left
                anchors.leftMargin: column.inset
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: strings.t("nc.level")
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                id: levelValue
                anchors.right: parent.right
                anchors.rightMargin: column.inset
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(24)
                horizontalAlignment: Text.AlignRight
                textFormat: Text.PlainText
                text: Commons.I18n.formatNumber(Math.round(levelSlider.shown))
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              ConduitSlider {
                id: levelSlider
                foreground: root.foreground
                accessibleName: strings.t("nc.level")
                anchors.left: levelLabel.right
                anchors.leftMargin: Style.space(10)
                anchors.right: levelValue.left
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                minimum: 1
                maximum: 20
                step: 1
                value: root.shownLevel
                onReleased: function(v) { root.setLevel(Math.round(v)) }
              }
            }

            Item {
              width: parent.width
              height: Math.max(voiceTitle.implicitHeight + voiceHint.implicitHeight, voiceSwitch.implicitHeight) + Style.space(4)

              Column {
                anchors.left: parent.left
                anchors.leftMargin: column.inset
                anchors.right: voiceSwitch.left
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(2)

                Text {
                  id: voiceTitle
                  textFormat: Text.PlainText
                  width: parent.width
                  elide: Text.ElideRight
                  text: strings.t("nc.voice.title")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }

                Text {
                  id: voiceHint
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: strings.t("nc.voice.hint")
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              ConduitSwitch {
                id: voiceSwitch
                anchors.right: parent.right
                anchors.rightMargin: column.inset
                anchors.verticalCenter: parent.verticalCenter
                checked: root.shownVoice
                foreground: root.foreground
                onToggled: root.setVoice(!root.shownVoice)
              }
            }
          }
        }

        // ================= equalizer =================

        Column {
          visible: root.ready && root.eqState !== null
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            width: parent.width
            leftPadding: column.inset
            topPadding: Style.space(4)
            text: strings.t("eq.title")
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          Item {
            width: parent.width
            height: presetDropdown.implicitHeight

            Dropdown {
              id: presetDropdown
              x: column.inset
              width: parent.width - column.inset * 2
              showLabel: false
              fontFamily: root.fontFamily
              value: root.shownPreset
              options: Model.PRESETS.map(function(p) { return { value: p, label: strings.t("preset." + p) } })
              onChanged: function(v) { root.setPreset(v) }
            }
          }

          ConduitEqColumns {
            x: column.inset
            width: column.width - column.inset * 2
            foreground: root.foreground
            fontFamily: root.fontFamily
            bands: root.eqState ? root.eqState.bands.map(function(b) {
              return { label: root.bandLabel(b.name), db: root.shownDb(b.name, b.db) }
            }) : []
            onCommitted: function(i, v) { root.setBand(root.eqState.bands[i].name, v) }
          }

          Item { width: 1; height: Style.space(2) }
        }
      }
    }
  }
}
