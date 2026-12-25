import QtQuick
import qs.Commons
import qs.Commons as Commons

// The fill behind one row of a group. Rows that belong together share one rounded surface: `first` and
// `last` say which corners are round, and a hairline sits between two rows. `hot` is the hover fill,
// `selected` the keyboard ring, drawn inside so nothing clips it. On a light ground the surface is
// lighter than the ground, on a dark one it is a soft ink tint. There is no outline.
Item {
  id: root
  property bool first: true
  property bool last: true
  property bool hot: false
  property bool selected: false
  property color foreground: Commons.Color.foreground
  property real radius: Style.space(15)

  readonly property color ground: Commons.Color.popups.background
  readonly property bool light: ground.hslLightness > 0.5
  function ink(a) { return Qt.alpha(foreground, a) }

  Rectangle {
    anchors.fill: parent
    color: root.light && root.ground.hslLightness < 0.97 ? Qt.rgba(1, 1, 1, 0.75) : root.ink(root.light ? 0.05 : 0.075)
    topLeftRadius: root.first ? root.radius : 0
    topRightRadius: topLeftRadius
    bottomLeftRadius: root.last ? root.radius : 0
    bottomRightRadius: bottomLeftRadius
  }
  Rectangle {
    anchors.fill: parent
    color: root.ink(root.hot ? 0.06 : 0)
    topLeftRadius: root.first ? root.radius : 0
    topRightRadius: topLeftRadius
    bottomLeftRadius: root.last ? root.radius : 0
    bottomRightRadius: bottomLeftRadius
    Behavior on color { ColorAnimation { duration: Style.duration(90) } }
  }
  Rectangle {
    visible: !root.first
    width: parent.width
    height: 1
    color: root.ink(0.08)
  }
  Rectangle {
    visible: root.selected
    anchors.fill: parent
    color: "transparent"
    border.width: 2
    border.color: root.foreground
    radius: Style.space(12)
    topLeftRadius: root.first ? root.radius : radius
    topRightRadius: topLeftRadius
    bottomLeftRadius: root.last ? root.radius : radius
    bottomRightRadius: bottomLeftRadius
  }
}
