import QtQuick
import qs.Commons
import qs.Commons as Commons

// Status light. state: "up" | "connecting" | "down" | "fault".
//   up         : filled dot; when `ambient` is on, a halo breathes in 4 steps of 700 ms
//   connecting : dashed ring that turns 1/8 per step
//   down       : empty ring
//   fault      : filled red dot, halo steps out and back
// `ambient` must only be true while the popup is open: with it off the LED is static and runs no timer.
Item {
  id: root
  property string state_: "down"
  property bool ambient: false
  property color ink: Commons.Color.foreground
  property color signal: Commons.Color.urgent
  property int size: Style.space(16)
  implicitWidth: size
  implicitHeight: size

  property int step: 0
  readonly property bool animated: ambient && Style.duration(1) > 0 && (state_ === "up" || state_ === "connecting" || state_ === "fault")
  readonly property var haloUp: [0.10, 0.16, 0.22, 0.16]

  Timer {
    interval: root.state_ === "connecting" ? 125 : (root.state_ === "fault" ? 250 : 700)
    running: root.animated
    repeat: true
    onTriggered: root.step = (root.step + 1) % (root.state_ === "connecting" ? 8 : 4)
  }
  onAnimatedChanged: if (!animated) step = 0
  onState_Changed: step = 0

  Accessible.role: Accessible.StaticText
  Accessible.name: state_

  Canvas {
    id: c
    anchors.fill: parent
    Connections { target: root; function onStepChanged() { c.requestPaint() } function onState_Changed() { c.requestPaint() } function onInkChanged() { c.requestPaint() } }
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      var s = root.state_, cx = width / 2, cy = height / 2, R = width / 2
      function css(col, a) { return "rgba(" + Math.round(col.r * 255) + "," + Math.round(col.g * 255) + "," + Math.round(col.b * 255) + "," + a + ")" }
      if (s === "up") {
        ctx.fillStyle = css(root.ink, root.animated ? root.haloUp[root.step] : 0.16)
        ctx.beginPath(); ctx.arc(cx, cy, R, 0, 6.2832); ctx.fill()
        ctx.fillStyle = css(root.ink, 1)
        ctx.beginPath(); ctx.arc(cx, cy, R * 0.42, 0, 6.2832); ctx.fill()
      } else if (s === "fault") {
        var out = root.animated && root.step % 2 === 1
        ctx.fillStyle = css(root.signal, out ? 0.26 : 0.14)
        ctx.beginPath(); ctx.arc(cx, cy, out ? R : R * 0.8, 0, 6.2832); ctx.fill()
        ctx.fillStyle = css(root.signal, 1)
        ctx.beginPath(); ctx.arc(cx, cy, R * 0.42, 0, 6.2832); ctx.fill()
      } else if (s === "connecting") {
        for (var i = 0; i < 8; i++) {
          var a = (i + root.step) * Math.PI / 4
          ctx.fillStyle = css(root.ink, i < 3 ? 1 : 0.3)
          ctx.beginPath(); ctx.arc(cx + Math.cos(a) * R * 0.62, cy + Math.sin(a) * R * 0.62, R * 0.14, 0, 6.2832); ctx.fill()
        }
      } else {
        ctx.strokeStyle = css(root.ink, 0.45); ctx.lineWidth = 1.5
        ctx.beginPath(); ctx.arc(cx, cy, R * 0.42, 0, 6.2832); ctx.stroke()
      }
    }
  }
}
