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
  // Words are set in a sans; the install command keeps the bar's monospace.
  readonly property string fontFamily: "Adwaita Sans"
  readonly property string monoFamily: bar ? bar.fontFamily : Style.font.family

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
  onOpenedChanged: {
    if (opened) {
      root.statusText = ""
      root.refresh()
    } else {
      root.cursorRow = ""
      root.cursorBand = 0
      root.bandHeld = false
    }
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

  // ---- keyboard --------------------------------------------------------------

  // Up and Down pick a control, Left and Right change it. The equalizer takes two steps: Left and
  // Right pick a band, Enter holds it so Up and Down move it, Enter or Escape lets go.
  property string cursorRow: ""
  property int cursorBand: 0
  property bool bandHeld: false
  readonly property var rows: ready
    ? Model.cursorRows(nc !== null, shownMode === "ambient", eqState !== null && eqState.bands.length > 0) : []

  // A row that left the screen (ambient sound switched off) hands the cursor back to the top.
  onRowsChanged: {
    if (cursorRow !== "" && rows.indexOf(cursorRow) < 0) cursorRow = rows.length ? rows[0] : ""
    if (cursorRow !== "eq") bandHeld = false
  }

  function nudgeBand(n) {
    var band = eqState.bands[cursorBand]
    var db = shownDb(band.name, band.db)
    var next = Math.max(-10, Math.min(10, db + n))
    if (next !== db) setBand(band.name, next)
  }

  function moveCursor(dx, dy) {
    if (cursorRow === "") {
      cursorRow = Model.stepRow(rows, "", 0)
    } else if (dy !== 0) {
      if (bandHeld) nudgeBand(-dy)
      else cursorRow = Model.stepRow(rows, cursorRow, dy)
    } else if (cursorRow === "mode") {
      var mode = Model.stepMode(shownMode, dx)
      if (mode !== shownMode) setMode(mode)
    } else if (cursorRow === "level") {
      var level = Math.max(1, Math.min(20, shownLevel + dx))
      if (level !== shownLevel) setLevel(level)
    } else if (cursorRow === "eq") {
      cursorBand = Math.max(0, Math.min(eqState.bands.length - 1, cursorBand + dx))
    }
  }

  // Returns true when the preset list is what Enter should open.
  function activateCursor() {
    if (cursorRow === "") cursorRow = Model.stepRow(rows, "", 0)
    else if (cursorRow === "voice") setVoice(!shownVoice)
    else if (cursorRow === "eq") bandHeld = !bandHeld
    else return cursorRow === "preset"
    return false
  }

  // The tint behind the control the cursor is on, as list rows use.
  component CursorMark: Rectangle {
    anchors.fill: parent
    anchors.margins: -Style.space(6)
    z: -1
    radius: Style.space(12)
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.08)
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
    padding: Style.space(24)
    contentWidth: panel.fittedContentWidth(Style.space(432))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(552))

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      // The open preset list has its own keys.
      blocked: presetDropdown.popupOpen
      onCloseRequested: {
        if (root.bandHeld) root.bandHeld = false
        else root.close()
      }
      onMoveRequested: function(dx, dy) {
        // A control clicked with the mouse keeps Qt's focus; the cursor keys take it back.
        keyCatcher.forceActiveFocus()
        if (!root.ready) blank.actionFocused = true
        else root.moveCursor(dx, dy)
      }
      onActivateRequested: {
        if (!root.ready) blank.activate()
        else if (root.activateCursor()) presetDropdown.open()
      }
      onTextKey: function(key) {
        if (key === "r") root.refreshNow()
        else if (key === "c" && root.snap.state === "missing") Quickshell.execDetached(["wl-copy", root.installCommand])
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        width: parent.width
        // The panel's padding is the only inset: everything starts at the same edge.
        spacing: Style.space(18)

        // ================= header =================

        Item {
          width: parent.width
          height: Math.max(titleColumn.implicitHeight, refreshButton.implicitHeight)

          readonly property var battery: root.ready && root.snap.battery ? root.snap.battery : null
          id: header

          Column {
            id: titleColumn
            anchors.left: parent.left
            anchors.right: charge.left
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              textFormat: Text.PlainText
              width: parent.width
              elide: Text.ElideRight
              text: strings.t("title")
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Math.round(Style.font.title * 1.2)
              font.weight: Font.DemiBold
            }
            Text {
              visible: root.ready && text !== ""
              textFormat: Text.PlainText
              width: parent.width
              elide: Text.ElideRight
              text: root.snap.name
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          // The battery is the one headline number: dots, with a word when charging or low.
          Row {
            id: charge
            visible: header.battery !== null
            anchors.right: refreshButton.left
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)
            Accessible.role: Accessible.ProgressBar
            Accessible.name: header.battery ? root.batteryText(header.battery) : ""

            Text {
              anchors.bottom: parent.bottom
              textFormat: Text.PlainText
              text: header.battery && header.battery.charging ? strings.t("battery.charging")
                : (header.battery && header.battery.percent <= root.lowBatteryPercent ? strings.t("battery.low") : "")
              visible: text !== ""
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            ConduitDotNumeral {
              anchors.bottom: parent.bottom
              pitch: Style.space(5)
              slots: String(header.battery ? header.battery.percent : 0).length
              lit: root.foreground
              text: header.battery ? String(header.battery.percent) : "-"
            }
            Text {
              anchors.bottom: parent.bottom
              textFormat: Text.PlainText
              text: "%"
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }

          ConduitIconButton {
            id: refreshButton
            anchors.right: parent.right
            anchors.rightMargin: -(width - Style.space(18)) / 2
            anchors.verticalCenter: parent.verticalCenter
            icon: "refresh"
            tooltipText: strings.t("tip.refresh")
            foreground: root.foreground
            fontFamily: root.fontFamily
            busy: root.asked && statusProc.running
            onClicked: root.refreshNow()
          }
        }

        // One line for what went wrong with the last change, or for a busy headset.
        Text {
          visible: root.statusText !== "" || root.busyNotice
          textFormat: Text.PlainText
          width: parent.width
          wrapMode: Text.WordWrap
          color: root.statusText !== "" ? root.foreground : root.dim
          font.bold: root.statusText !== ""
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
              anchors.right: copyButton.left
              anchors.rightMargin: Style.space(12)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              wrapMode: Text.WrapAnywhere
              text: root.installCommand
              color: root.foreground
              font.family: root.monoFamily
              font.pixelSize: Style.font.bodySmall
            }

            ConduitIconButton {
              id: copyButton
              anchors.right: parent.right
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
          spacing: Style.space(6)

          ConduitSectionLabel {
            text: strings.t("nc.title")
            foreground: root.foreground
            font.family: root.fontFamily
          }

          ConduitSegmented {
            id: modeGroup
            foreground: root.foreground
            fontFamily: root.fontFamily
            options: [
              { value: "nc", label: strings.t("nc.nc") },
              { value: "ambient", label: strings.t("nc.ambient") },
              { value: "off", label: strings.t("nc.off") }
            ]
            value: root.shownMode
            onChanged: function(v) { root.setMode(v) }

            CursorMark { visible: root.cursorRow === "mode"; radius: height / 2 }
          }

          // Ambient sound only: how much outside sound comes through, and focus on voice.
          Item {
            visible: root.shownMode === "ambient"
            width: parent.width
            height: Style.space(42)

            CursorMark { visible: root.cursorRow === "level"; anchors.topMargin: 0; anchors.bottomMargin: 0 }

            Text {
              id: levelLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(96)
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: strings.t("nc.level")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }

            Text {
              id: levelValue
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(24)
              horizontalAlignment: Text.AlignRight
              textFormat: Text.PlainText
              text: Commons.I18n.formatNumber(Math.round(levelSlider.shown))
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              font.weight: Font.DemiBold
            }

            ConduitSlider {
              id: levelSlider
              foreground: root.foreground
              accessibleName: strings.t("nc.level")
              anchors.left: levelLabel.right
              anchors.leftMargin: Style.space(12)
              anchors.right: levelValue.left
              anchors.rightMargin: Style.space(12)
              anchors.verticalCenter: parent.verticalCenter
              minimum: 1
              maximum: 20
              step: 1
              value: root.shownLevel
              onReleased: function(v) { root.setLevel(Math.round(v)) }
            }
          }

          ConduitToggleRow {
            visible: root.shownMode === "ambient"
            width: parent.width
            title: strings.t("nc.voice.title")
            subtitle: strings.t("nc.voice.hint")
            checked: root.shownVoice
            foreground: root.foreground
            fontFamily: root.fontFamily
            onToggled: root.setVoice(!root.shownVoice)

            CursorMark { visible: root.cursorRow === "voice" }
          }
        }

        // ================= equalizer =================

        Column {
          visible: root.ready && root.eqState !== null
          width: parent.width
          spacing: Style.space(12)

          // The preset shares the section title's line.
          Item {
            width: parent.width
            height: presetDropdown.implicitHeight
            // The open list is drawn over the columns below.
            z: 1

            ConduitSectionLabel {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              height: implicitHeight
              text: strings.t("eq.title")
              foreground: root.foreground
              font.family: root.fontFamily
            }

            Dropdown {
              id: presetDropdown
              anchors.right: parent.right
              width: Style.space(192)
              showLabel: false
              fontFamily: root.fontFamily
              value: root.shownPreset
              options: Model.PRESETS.map(function(p) { return { value: p, label: strings.t("preset." + p) } })
              hasCursor: root.cursorRow === "preset"
              onChanged: function(v) { root.setPreset(v) }
              onPopupOpenChanged: if (!popupOpen) Qt.callLater(keyCatcher.forceActiveFocus)
            }
          }

          Item {
            width: parent.width
            height: eqColumns.implicitHeight

            ConduitEqColumns {
              id: eqColumns
              width: parent.width
              foreground: root.foreground
              fontFamily: root.fontFamily
              bands: root.eqState ? root.eqState.bands.map(function(b) {
                return { label: root.bandLabel(b.name), db: root.shownDb(b.name, b.db) }
              }) : []
              onCommitted: function(i, v) { root.setBand(root.eqState.bands[i].name, v) }
            }

            // The band the keyboard is on; a border while it is held and Up and Down move it.
            Rectangle {
              readonly property int count: eqColumns.bands.length
              readonly property int slot: keyCatcher.LayoutMirroring.enabled ? count - 1 - root.cursorBand : root.cursorBand
              visible: root.cursorRow === "eq" && count > 0
              x: slot * eqColumns.colWidth + Style.space(4)
              z: -1
              width: eqColumns.colWidth - Style.space(8)
              height: eqColumns.implicitHeight
              radius: Style.space(8)
              color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.08)
              border.width: root.bandHeld ? 2 : 0
              border.color: root.foreground
            }
          }
        }
      }
    }
  }
}
