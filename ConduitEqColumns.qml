import QtQuick
import qs.Commons
import qs.Commons as Commons

// An equalizer as one dot matrix: a column per band, a row per dB step, drawn from the zero row
// outward, so the curve reads at a glance. Drag a column up or down, or focus it and use Up and Down
// (Page Up and Page Down move 5). Under each column: the value (bold, dim at 0) and the band name.
// bands: [{ label: "400", db: 3 }, ...]. `committed(index, db)` fires once per gesture, on release
// or key press, so the headset gets one write per drag. For more than ten bands, or a narrow
// popup, use a list of bipolar ConduitSliders instead.
Item {
  id: root

  property var bands: []
  property int range: 10
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  readonly property color dim: Qt.darker(foreground, 1.55)

  signal committed(int index, int db)

  readonly property real rowPitch: Style.space(10)
  readonly property real colHeight: (2 * range) * rowPitch + Style.space(16)
  readonly property real colWidth: bands.length > 0 ? width / bands.length : width

  implicitHeight: colHeight + Style.space(44)
  implicitWidth: Style.space(52) * Math.max(1, bands.length)

  function fmt(v) { return (v > 0 ? "+" : (v < 0 ? "−" : "")) + Commons.I18n.formatNumber(Math.abs(v)) }

  Row {
    anchors.fill: parent
    Repeater {
      model: root.bands
      delegate: Item {
        id: col
        required property int index
        required property var modelData
        property int live: modelData.db
        readonly property bool dragging: area.pressed
        readonly property int shown: dragging ? live : modelData.db
        width: root.colWidth
        height: root.height
        activeFocusOnTab: root.enabled
        Accessible.role: Accessible.Slider
        Accessible.name: String(col.modelData.label)

        function setFromY(y) {
          var v = Math.round(root.range - (y - Style.space(8)) / root.rowPitch)
          live = Math.max(-root.range, Math.min(root.range, v))
        }
        function nudge(n) {
          var v = Math.max(-root.range, Math.min(root.range, shown + n))
          if (v !== shown) { live = v; root.committed(index, v) }
        }

        Repeater {
          model: 2 * root.range + 1
          delegate: Rectangle {
            required property int index
            readonly property int s: root.range - index
            readonly property bool lit: col.shown >= 0 ? (s >= 0 && s <= col.shown) : (s <= 0 && s >= col.shown)
            readonly property bool zero: s === 0
            width: Style.space(lit ? 7 : (zero ? 5 : 3.4))
            height: width
            radius: width / 2
            x: col.width / 2 - width / 2
            y: Style.space(8) + index * root.rowPitch - height / 2
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, lit ? 1 : (zero ? 0.6 : 0.3))
          }
        }

        Text {
          y: root.colHeight + Style.space(4)
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          text: root.fmt(col.shown)
          color: col.shown === 0 ? root.dim : root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: col.shown !== 0
        }
        Text {
          y: root.colHeight + Style.space(22)
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          elide: Text.ElideRight
          text: String(col.modelData.label)
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Rectangle {
          visible: col.activeFocus
          x: Style.space(4)
          width: parent.width - Style.space(8)
          height: root.colHeight
          radius: Style.space(8)
          color: "transparent"
          border.width: 2
          border.color: root.foreground
        }

        MouseArea {
          id: area
          x: 0
          width: parent.width
          height: root.colHeight
          enabled: root.enabled
          preventStealing: true
          cursorShape: Qt.SizeVerCursor
          onPressed: function(e) { col.forceActiveFocus(); col.setFromY(e.y) }
          onPositionChanged: function(e) { if (pressed) col.setFromY(e.y) }
          onReleased: function(e) { col.setFromY(e.y); root.committed(col.index, col.live) }
        }

        Keys.onPressed: function(e) {
          var n = 0
          if (e.key === Qt.Key_Up) n = 1
          else if (e.key === Qt.Key_Down) n = -1
          else if (e.key === Qt.Key_PageUp) n = 5
          else if (e.key === Qt.Key_PageDown) n = -5
          else return
          col.nudge(n)
          e.accepted = true
        }
      }
    }
  }
}
