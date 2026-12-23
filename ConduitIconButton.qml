import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// A round icon button for popup headers and rows, with a small dot icon (ConduitDotIcon, 8 x 8 dots = 16 px).
// No outline: a soft ink tint on hover (6 %), 12 % while pressed, press scale 0.97. `icon` is a key of
// Glyphs.ICONS; change it and the dots morph. Set `busy` while the work it started runs: the icon turns in
// quarter steps (so the dots stay on the grid), always completes a full turn, and clicks are ignored. Keyboard focus is a 2 px ring. Set `tooltipText` for the hover label.
Item {
  id: root

  property string icon: "dot-ok"
  property string tooltipText: ""
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property bool focusable: false
  property real size: Style.space(34)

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
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, root.down ? 0.12 : (root.hot ? 0.06 : 0))
    border.width: root.activeFocus ? 2 : 0
    border.color: root.foreground
    Behavior on color { ColorAnimation { duration: Style.duration(root.down ? 80 : 90) } }
  }

  ConduitDotIcon {
    anchors.centerIn: parent
    name: root.icon
    small: true
    pitch: 2
    lit: root.foreground
    unlit: "transparent"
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
