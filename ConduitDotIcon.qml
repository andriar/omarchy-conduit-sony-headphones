import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Glyphs.js" as Glyphs

// A dot icon from Glyphs.js: 11 x 11, or 8 x 8 when `small` is set and that icon has a small drawing.
// Change `name` and the dots morph into the new icon.
Item {
  id: root
  property string name: "dot-ok"
  property real pitch: 2
  property bool small: false
  property color lit: Commons.Color.foreground
  property color unlit: Qt.rgba(lit.r, lit.g, lit.b, 0.16)
  implicitWidth: matrix.implicitWidth
  implicitHeight: matrix.implicitHeight

  ConduitDotMatrix {
    id: matrix
    pattern: (root.small && Glyphs.SMALL_ICONS[root.name]) || Glyphs.ICONS[root.name] || Glyphs.ICONS["dot-ok"]
    pitch: root.pitch
    lit: root.lit
    unlit: root.unlit
  }
}
