import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import "Glyphs.js" as Glyphs

// A line icon from Glyphs.LINE_ICONS. A name that has no line drawing falls back to its dots.
Item {
  id: root
  property string name: "info"
  property color color: Commons.Color.foreground
  property real size: Style.space(17)

  readonly property string path: Glyphs.LINE_ICONS[name] || ""
  implicitWidth: size
  implicitHeight: size

  Shape {
    visible: root.path !== ""
    anchors.centerIn: parent
    width: 18
    height: 18
    scale: root.size / 18
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: root.color
      strokeWidth: 1.6
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      PathSvg { path: root.path }
    }
  }
  Loader {
    anchors.centerIn: parent
    active: root.path === ""
    sourceComponent: ConduitDotIcon {
      name: root.name
      small: true
      lit: root.color
      unlit: "transparent"
    }
  }
}
