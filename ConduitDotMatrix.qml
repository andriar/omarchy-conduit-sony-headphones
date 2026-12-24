import QtQuick
import qs.Commons

// A grid of dots that morphs from one pattern to the next, dot by dot (1 -> 2, play -> pause).
// Only the dots that differ change: each shrinks for one tick, then lights up (or goes dark)
// in its new state. Columns start one after the other, left to right. The steps are stepped,
// never eased: the dots behave like a display refreshing. With animations off the swap is instant.
// An idle matrix draws nothing and runs no timers.
Item {
  id: root

  // Rows of "#" (lit) and "." (dark), all the same length.
  property var pattern: []
  property real pitch: 6
  property real dotSize: Math.max(2, Math.round(pitch * 0.62))
  property color lit: Commons.Color.foreground
  property color unlit: Qt.rgba(lit.r, lit.g, lit.b, 0.16)
  // Dots draw as plain squares of this fill when false (not used by the bar).
  property bool animate: true
  // Square dots that fill their cell: for icons drawn at a 1 px pitch, where round dots would blur.
  property bool square: false

  readonly property int rows: pattern.length
  readonly property int cols: pattern.length > 0 ? String(pattern[0]).length : 0
  implicitWidth: cols * pitch
  implicitHeight: rows * pitch

  readonly property int tickMs: 60
  readonly property int staggerMs: cols > 1 ? Math.min(40, Math.floor(160 / (cols - 1))) : 0
  readonly property int totalMs: (cols - 1) * staggerMs + tickMs + 20

  property var _from: []
  property var _to: []
  property real _t: totalMs
  property int _frame: -1

  function _bit(rowsArr, r, c) {
    var s = rowsArr[r]
    return s !== undefined && s.charAt(c) === "#"
  }

  // 0 = dark, 1 = lit, 2 = changing (shrunk for one tick), at the current time
  function _state(r, c) {
    var a = _bit(_from, r, c), b = _bit(_to, r, c)
    if (a === b) return b ? 1 : 0
    var d = _t - c * staggerMs
    if (d < 0) return a ? 1 : 0
    if (d < tickMs) return 2
    return b ? 1 : 0
  }

  // What is on screen right now, as the starting point of the next morph.
  function _snapshot() {
    var out = []
    for (var r = 0; r < rows; r++) {
      var s = ""
      for (var c = 0; c < cols; c++) s += (_state(r, c) === 1 ? "#" : ".")
      out.push(s)
    }
    return out
  }

  onPatternChanged: {
    var same = _to.length === pattern.length && (pattern.length === 0 || String(_to[0]).length === String(pattern[0]).length)
    _from = (same && animate) ? _snapshot() : pattern
    _to = pattern
    morph.stop()
    _t = 0
    _frame = -1
    if (!same || !animate) { _t = totalMs; canvas.requestPaint(); return }
    morph.start()
    canvas.requestPaint()
  }

  on_TChanged: {
    var f = Math.floor(_t / 20)
    if (f !== _frame) { _frame = f; canvas.requestPaint() }
  }
  onLitChanged: canvas.requestPaint()
  onUnlitChanged: canvas.requestPaint()
  onPitchChanged: canvas.requestPaint()

  NumberAnimation {
    id: morph
    target: root
    property: "_t"
    from: 0
    to: root.totalMs
    duration: Style.duration(root.totalMs)
    easing.type: Easing.Linear
    onFinished: canvas.requestPaint()
  }

  function _css(c) {
    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a + ")"
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      var litCss = root._css(root.lit), offCss = root._css(root.unlit)
      var R = root.dotSize / 2
      for (var r = 0; r < root.rows; r++) {
        for (var c = 0; c < root.cols; c++) {
          var st = root._state(r, c)
          ctx.fillStyle = st === 1 ? litCss : offCss
          if (root.square) { if (st !== 2) ctx.fillRect(c * root.pitch, r * root.pitch, root.pitch, root.pitch); continue }
          ctx.beginPath()
          ctx.arc(c * root.pitch + root.pitch / 2, r * root.pitch + root.pitch / 2, st === 2 ? R * 0.4 : R, 0, Math.PI * 2)
          ctx.fill()
        }
      }
    }
  }

  Component.onCompleted: { _to = pattern; _from = pattern; _t = totalMs }
}
