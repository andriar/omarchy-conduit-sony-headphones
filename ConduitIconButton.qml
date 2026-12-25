import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// A round icon button for popup headers and rows, with a line icon (ConduitIcon, 18 px).
// No outline: a soft ink tint on hover (10 %), 16 % while pressed, press scale 0.97. `icon` is a key of
// Glyphs.LINE_ICONS; a name found only in Glyphs.ICONS is drawn in dots. `active` fills the button, for a
// toggle that is on. Set `busy` while the work it started runs: the icon turns in
// quarter steps, always completes a full turn, and clicks are ignored. Keyboard focus is a 2 px ring. Set `tooltipText` for the hover label.
Item {
  id: root

  property string icon: "dot-ok"
  property string tooltipText: ""
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property bool focusable: false
  property real size: Style.space(30)
  property bool active: false

  property bool busy: false

  signal clicked()

  // Latched: work that ends at once still shows one full turn.
  property bool turning: false
  property int step: 0
  function activate() { if (!busy && !turning) clicked() }
  onBusyChanged: if (busy && Style.duration(1) > 0) turning = true

  Timer {
    interval: 120
    repeat: true
    running: root.turning && root.visible
    onTriggered: {
      root.step++
      if (!root.busy && root.step % 4 === 0) root.turning = false
    }
    onRunningChanged: if (!running) { root.turning = false; root.step = 0 }
  }

  readonly property bool hot: mouse.containsMouse && enabled
  readonly property bool down: mouse.pressed && enabled

  implicitWidth: size
  implicitHeight: size
  opacity: enabled ? 1 : 0.45
  scale: down ? 0.97 : 1
  activeFocusOnTab: focusable
  Accessible.role: Accessible.Button
  Accessible.name: root.tooltipText
  Keys.onReturnPressed: root.activate()
  Keys.onEnterPressed: root.activate()
  Keys.onSpacePressed: root.activate()
  Component.onCompleted: if (busy && Style.duration(1) > 0) turning = true

  Behavior on scale { NumberAnimation { duration: Style.duration(root.down ? 80 : 120); easing.type: Easing.OutCubic } }

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b,
      root.active ? (root.down ? 0.76 : (root.hot ? 0.88 : 1)) : (root.down ? 0.16 : (root.hot ? 0.10 : 0)))
    border.width: root.activeFocus ? 2 : 0
    border.color: root.active ? Commons.Color.background : root.foreground
    Behavior on color { ColorAnimation { duration: Style.duration(root.down ? 80 : 90) } }
  }

  ConduitIcon {
    anchors.centerIn: parent
    name: root.icon
    color: root.active ? Commons.Color.background : root.foreground
    rotation: (root.step % 4) * 90
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: { if (root.focusable) root.forceActiveFocus(); root.activate() }
  }

  PanelToolTip {
    visible: root.tooltipText !== "" && mouse.containsMouse
    text: root.tooltipText
    fontFamily: root.fontFamily
  }
}
