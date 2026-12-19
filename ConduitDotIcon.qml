import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Glyphs.js" as Glyphs

// An 11 x 11 dot icon from Glyphs.js. Change `name` and the dots morph into the new icon.
Item {
  id: root
  property string name: "dot-ok"
  property real pitch: 2
  property color lit: Commons.Color.foreground
  property color unlit: Qt.rgba(lit.r, lit.g, lit.b, 0.16)
  implicitWidth: matrix.implicitWidth
  implicitHeight: matrix.implicitHeight

  ConduitDotMatrix {
    id: matrix
    pattern: Glyphs.ICONS[root.name] || Glyphs.ICONS["dot-ok"]
    pitch: root.pitch
    lit: root.lit
    unlit: root.unlit
  }
}
