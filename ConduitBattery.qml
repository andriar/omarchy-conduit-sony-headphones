import QtQuick
import qs.Commons
import qs.Commons as Commons

// A device battery: the level as a dot numeral and a gauge of ten dots, one per 10 %.
//   normal   : ink dots, the last lit dot rounds up (84 % shows nine)
//   charging : the next unlit dot blinks in two steps of 700 ms
//   low      : the lit dots become rings (shape and the word "Low", never red: red means a fault)
//   unknown  : percent < 0 shows a dash and ten dim dots
Item {
  id: root

  property int percent: -1
  property bool charging: false
  property int lowPercent: 20
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property string accessibleText: ""

  readonly property bool known: percent >= 0
  readonly property bool low: known && !charging && percent <= lowPercent
  readonly property int lit: known ? Math.ceil(Math.min(100, percent) / 10) : 0

  implicitWidth: Math.max(numeral.implicitWidth + Style.space(14), gauge.implicitWidth)
  implicitHeight: numeral.implicitHeight + Style.space(10) + gauge.implicitHeight
  Accessible.role: Accessible.ProgressBar
  Accessible.name: root.accessibleText !== "" ? root.accessibleText : (known ? percent + " %" : "")

  ConduitDotNumeral {
    id: numeral
    pitch: Style.space(8)
    slots: 3
    lit: root.foreground
    text: root.known ? String(Math.min(100, root.percent)) : "-"
  }

  Text {
    visible: root.known
    anchors.left: numeral.right
    anchors.leftMargin: Style.space(4)
    anchors.bottom: numeral.bottom
    textFormat: Text.PlainText
    text: "%"
    color: Qt.tint(Commons.Color.background, Qt.alpha(root.foreground, 0.65))
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  Row {
    id: gauge
    y: numeral.height + Style.space(10)
    spacing: Style.space(8)

    Repeater {
      model: 10
      delegate: Rectangle {
        required property int index
        readonly property bool on: index < root.lit
        readonly property bool next: root.charging && index === root.lit
        width: Style.space(on || next ? 8 : 5)
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        color: (root.low && on) ? "transparent" : root.foreground
        border.width: (root.low && on) ? 1.5 : 0
        border.color: root.foreground
        opacity: on ? 1 : (next ? (blink.on ? 1 : 0.22) : 0.22)
      }
    }
  }

  Timer {
    id: blink
    property bool on: false
    interval: 700
    repeat: true
    running: root.charging && root.known && Style.duration(1) > 0
    onTriggered: on = !on
    onRunningChanged: if (!running) on = false
  }
}
