import QtQuick
import qs.Commons
import qs.Commons as Commons

// On/off switch of the Conduit Dot design. OFF is a soft ink tint (it brightens on hover); ON fills the
// track with ink and the knob takes the background colour. No outline. The knob stretches while
// pressed and slides in 140 ms. While busy the knob blinks in two steps.
Item {
  id: root

  property bool checked: false
  property bool busy: false
  property color foreground: Commons.Color.foreground

  signal toggled()

  implicitWidth: Style.space(33)
  implicitHeight: Style.space(18)

  Rectangle {
    id: track
    anchors.fill: parent
    radius: height / 2
    color: root.checked
      ? root.foreground
      : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, mouse.containsMouse ? 0.24 : 0.16)

    Behavior on color { ColorAnimation { duration: Style.duration(120) } }

    Rectangle {
      id: knob
      height: track.height - 2 * Style.space(3)
      width: mouse.pressed ? Math.round(height * 1.35) : height
      radius: height / 2
      anchors.verticalCenter: parent.verticalCenter
      x: root.checked ? track.width - width - Style.space(3) : Style.space(3)
      color: root.checked ? Commons.Color.background : root.foreground
      scale: (!root.checked && mouse.containsMouse) ? 1.1 : 1
      opacity: root.busy ? (blink.on ? 0.3 : 1) : 1

      Behavior on x { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on width { NumberAnimation { duration: Style.duration(80); easing.type: Easing.OutCubic } }
      Behavior on scale { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }
    }
  }

  // Busy blink: two steps, only while busy (no timer otherwise).
  Timer {
    id: blink
    property bool on: false
    interval: 250
    repeat: true
    running: root.busy && Style.duration(1) > 0
    onTriggered: on = !on
    onRunningChanged: if (!running) on = false
  }

  // The switch is small; the area that takes the click is not.
  MouseArea {
    id: mouse
    anchors.fill: parent
    anchors.margins: -Style.space(6)
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: if (!root.busy) root.toggled()
  }
}
