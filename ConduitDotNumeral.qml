import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Glyphs.js" as Glyphs

// A number written in 5 x 7 dots. It keeps a fixed number of slots (right aligned), so a value
// that gains or loses a digit does not change the grid, and the dots morph from one value to the next.
Item {
  id: root
  property string text: "-"
  property int slots: 3
  property real pitch: 8
  property color lit: Commons.Color.foreground
  property color unlit: Qt.rgba(lit.r, lit.g, lit.b, 0.16)

  readonly property var rows: {
    var t = String(root.text)
    while (t.length < root.slots) t = " " + t
    return Glyphs.textRows(t.slice(-root.slots))
  }
  implicitWidth: matrix.implicitWidth
  implicitHeight: matrix.implicitHeight
  Accessible.role: Accessible.StaticText
  Accessible.name: root.text

  ConduitDotMatrix {
    id: matrix
    pattern: root.rows
    pitch: root.pitch
    lit: root.lit
    unlit: root.unlit
  }
}
