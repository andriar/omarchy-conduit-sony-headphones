import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Glyphs.js" as Glyphs

// A dot icon from Glyphs.js: 11 x 11 round dots, or 16 x 16 square 1 px dots when `small` is set and
// that icon has a button drawing.
// Change `name` and the dots morph into the new icon.
Item {
  id: root
  property string name: "dot-ok"
  property real pitch: 2
  property bool small: false
  property color lit: Commons.Color.foreground
  property color unlit: Qt.rgba(lit.r, lit.g, lit.b, 0.16)
  readonly property bool fine: small && Glyphs.SMALL_ICONS[name] !== undefined
  implicitWidth: matrix.implicitWidth
  implicitHeight: matrix.implicitHeight

  ConduitDotMatrix {
    id: matrix
    pattern: (root.fine && Glyphs.SMALL_ICONS[root.name]) || Glyphs.ICONS[root.name] || Glyphs.ICONS["dot-ok"]
    pitch: root.fine ? 1 : root.pitch
    dotSize: root.fine ? 1 : Math.max(2, Math.round(root.pitch * 0.62))
    square: root.fine
    lit: root.lit
    unlit: root.unlit
  }
}
