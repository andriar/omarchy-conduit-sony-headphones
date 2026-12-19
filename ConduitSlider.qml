import QtQuick
import qs.Commons
import qs.Commons as Commons

// A value on a line of dots of the Conduit Dot design: one dot per step, a round thumb on the
// current one. Unipolar (minimum >= 0): the dots from the minimum up to the value are lit.
// Bipolar (minimum < 0): the zero dot is larger and the lit dots run from zero to the value.
// The thumb jumps from dot to dot, never eased. While dragging, `liveValue` follows the pointer;
// `released(value)` fires once when the pointer is let go, or on each key press, so the device
// gets one write per gesture. Above 40 steps (or when dots would be closer than 5 px) it
// falls back to a plain track with the same thumb. Show the value next to it, not inside it.
Item {
  id: root

  property real minimum: 0
  property real maximum: 10
  property int step: 1
  property real value: 0
  property color foreground: Commons.Color.foreground
  property string accessibleName: ""

  readonly property bool dragging: mouse.pressed
  property real liveValue: value
  readonly property real shown: dragging ? liveValue : value
  readonly property bool bipolar: minimum < 0
  readonly property int steps: Math.max(1, Math.round((maximum - minimum) / step))
  readonly property real pad: Style.space(8)
  readonly property real pitch: (width - 2 * pad) / steps
  readonly property bool dotted: steps <= 40 && pitch >= 5

  signal released(real value)

  implicitHeight: Style.space(28)
  implicitWidth: Style.space(200)
  opacity: enabled ? 1 : 0.45
  activeFocusOnTab: enabled

  Accessible.role: Accessible.Slider
  Accessible.name: root.accessibleName
  Accessible.onIncreaseAction: root.nudge(1)
  Accessible.onDecreaseAction: root.nudge(-1)

  function snap(v) {
    var s = Math.round((v - minimum) / step)
    return Math.max(minimum, Math.min(maximum, minimum + s * step))
  }
  function indexOf(v) { return Math.round((v - minimum) / step) }
  function xOf(i) { return pad + i * pitch }
  function fromX(x) { return snap(minimum + (x - pad) / pitch * step) }
  function nudge(n) {
    var v = snap(shown + n * step)
    if (v !== shown) { liveValue = v; released(v) }
  }

  // Plain track, used only when there are too many steps for dots.
  Rectangle {
    visible: !root.dotted
    x: root.pad
    width: root.width - 2 * root.pad
    height: Style.space(4)
    radius: height / 2
    anchors.verticalCenter: parent.verticalCenter
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)
  }

  Repeater {
    model: root.dotted ? root.steps + 1 : 0
    delegate: Rectangle {
      required property int index
      readonly property real v: root.minimum + index * root.step
      readonly property bool zero: root.bipolar && v === 0
      readonly property bool lit: root.bipolar
        ? (root.shown >= 0 ? (v >= 0 && v <= root.shown) : (v <= 0 && v >= root.shown))
        : v <= root.shown
      width: Style.space(lit || zero ? 7 : 4)
      height: width
      radius: width / 2
      x: root.xOf(index) - width / 2
      anchors.verticalCenter: parent.verticalCenter
      color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, lit ? 1 : (zero ? 0.5 : 0.22))
    }
  }

  Rectangle {
    id: thumb
    readonly property int size: Style.space(mouse.pressed ? 20 : (mouse.containsMouse ? 18 : 16))
    width: size
    height: size
    radius: size / 2
    x: root.xOf(root.indexOf(root.shown)) - size / 2
    anchors.verticalCenter: parent.verticalCenter
    color: root.foreground
    Behavior on width { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }
  }

  // Keyboard focus: a 2 px ring, 2 px off the thumb.
  Rectangle {
    visible: root.activeFocus
    width: thumb.width + Style.space(8)
    height: width
    radius: width / 2
    x: thumb.x + thumb.width / 2 - width / 2
    anchors.verticalCenter: parent.verticalCenter
    color: "transparent"
    border.width: 2
    border.color: root.foreground
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    preventStealing: true
    cursorShape: Qt.PointingHandCursor
    onPressed: function(e) { root.forceActiveFocus(); root.liveValue = root.fromX(e.x) }
    onPositionChanged: function(e) { if (pressed) root.liveValue = root.fromX(e.x) }
    onReleased: function(e) { root.liveValue = root.fromX(e.x); root.released(root.liveValue) }
  }

  Keys.onPressed: function(e) {
    var rtl = Commons.I18n.rightToLeft
    var n = 0
    if (e.key === Qt.Key_Right) n = rtl ? -1 : 1
    else if (e.key === Qt.Key_Left) n = rtl ? 1 : -1
    else if (e.key === Qt.Key_Up) n = 1
    else if (e.key === Qt.Key_Down) n = -1
    else if (e.key === Qt.Key_PageUp) n = 5
    else if (e.key === Qt.Key_PageDown) n = -5
    else if (e.key === Qt.Key_Home) n = -steps
    else if (e.key === Qt.Key_End) n = steps
    else return
    root.nudge(n)
    e.accepted = true
  }
}
