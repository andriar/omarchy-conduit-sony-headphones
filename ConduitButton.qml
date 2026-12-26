import QtQuick
import qs.Commons
import qs.Commons as Commons

// Pill button of the Conduit Dot design. No outlines, only fills:
//   primary   : filled with ink, text in the background colour (the one main action of a view)
//   (default) : a soft ink tint (10 %); hover 16 %, press 22 %
//   danger    : looks like the default; the two-step confirm carries the warning, not a colour
//   quiet     : text only until hovered, for the action you should not reach for (delete)
// Press scales to 0.97.
Rectangle {
  id: root

  property string text: ""
  property bool primary: false
  property bool danger: false
  property bool quiet: false
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family

  // Set by a panel's key handling to show that Enter will press this button.
  property bool focused: false

  signal clicked()

  readonly property bool hot: mouse.containsMouse && enabled
  readonly property bool down: mouse.pressed && enabled

  implicitHeight: Style.space(36)
  implicitWidth: label.implicitWidth + (quiet ? 0 : Style.space(36))
  radius: height / 2
  border.width: focused ? 2 : 0
  border.color: primary ? Commons.Color.background : foreground
  opacity: enabled ? 1 : 0.45
  scale: down ? 0.97 : 1

  color: primary
    ? Qt.rgba(foreground.r, foreground.g, foreground.b, down ? 0.76 : (hot ? 0.88 : 1))
    : Qt.rgba(foreground.r, foreground.g, foreground.b, quiet ? 0 : (down ? 0.22 : (hot ? 0.16 : 0.10)))

  Behavior on color { ColorAnimation { duration: Style.duration(root.down ? 80 : 90) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(root.down ? 80 : 120); easing.type: Easing.OutCubic } }

  Text {
    id: label
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.text
    color: root.primary ? Commons.Color.background : root.foreground
    opacity: root.quiet && !root.hot ? 0.6 : 1
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle
    font.weight: root.primary ? Font.DemiBold : Font.Normal
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
