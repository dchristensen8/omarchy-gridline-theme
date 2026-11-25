import QtQuick
import qs.Commons as Commons

// Minimalist rounded-square window-border frame with a glowing accent comet
// arc sweeping around the top-right corner into a bright white spark dot.
// Dims to a clean monochrome outline when Spark is muted.
Canvas {
  id: root

  property real iconSize: 16
  property color frameColor: Commons.Color.foreground
  property color accentColor: Commons.Color.accent
  property bool sparkActive: true

  implicitWidth: iconSize
  implicitHeight: iconSize
  width: iconSize
  height: iconSize
  antialiasing: true

  onFrameColorChanged: requestPaint()
  onAccentColorChanged: requestPaint()
  onSparkActiveChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()

  function rgbaStr(c, a) {
    var r = Math.round(c.r * 255)
    var g = Math.round(c.g * 255)
    var b = Math.round(c.b * 255)
    return "rgba(" + r + "," + g + "," + b + "," + a + ")"
  }

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()

    var w = width
    var h = height
    var s = Math.min(w, h)
    if (s <= 0) return

    var strokeW = Math.max(1.2, s * 0.095)
    var pad = strokeW * 1.15
    var x = (w - s) / 2 + pad
    var y = (h - s) / 2 + pad
    var bw = s - pad * 2
    var bh = s - pad * 2
    var r = Math.min(bw, bh) * 0.24

    // 1. Base rounded-square window-border frame
    ctx.beginPath()
    ctx.moveTo(x + r, y)
    ctx.lineTo(x + bw - r, y)
    ctx.arcTo(x + bw, y, x + bw, y + r, r)
    ctx.lineTo(x + bw, y + bh - r)
    ctx.arcTo(x + bw, y + bh, x + bw - r, y + bh, r)
    ctx.lineTo(x + r, y + bh)
    ctx.arcTo(x, y + bh, x, y + bh - r, r)
    ctx.lineTo(x, y + r)
    ctx.arcTo(x, y, x + r, y, r)
    ctx.closePath()

    ctx.lineWidth = strokeW
    ctx.strokeStyle = rgbaStr(root.frameColor, root.sparkActive ? 0.42 : 0.36)
    ctx.stroke()

    if (!root.sparkActive) return

    // Comet path: starts along the top edge, sweeps around top-right corner,
    // and terminates in a bright white spark head partway down the right edge.
    var tailX = x + bw * 0.22
    var tailY = y
    var headX = x + bw
    var headY = y + bh * 0.56

    // 2. Soft outer accent bloom along the comet arc
    ctx.save()
    ctx.beginPath()
    ctx.moveTo(tailX, tailY)
    ctx.lineTo(x + bw - r, y)
    ctx.arcTo(x + bw, y, x + bw, y + r, r)
    ctx.lineTo(headX, headY)

    var bloomGrad = ctx.createLinearGradient(tailX, tailY, headX, headY)
    bloomGrad.addColorStop(0.0, rgbaStr(root.accentColor, 0.0))
    bloomGrad.addColorStop(0.55, rgbaStr(root.accentColor, 0.26))
    bloomGrad.addColorStop(1.0, rgbaStr(root.accentColor, 0.42))

    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    ctx.lineWidth = strokeW * 2.5
    ctx.strokeStyle = bloomGrad
    ctx.stroke()
    ctx.restore()

    // 3. Crisp glowing accent comet core arc
    ctx.save()
    ctx.beginPath()
    ctx.moveTo(tailX, tailY)
    ctx.lineTo(x + bw - r, y)
    ctx.arcTo(x + bw, y, x + bw, y + r, r)
    ctx.lineTo(headX, headY)

    var cometGrad = ctx.createLinearGradient(tailX, tailY, headX, headY)
    cometGrad.addColorStop(0.0, rgbaStr(root.accentColor, 0.0))
    cometGrad.addColorStop(0.35, rgbaStr(root.accentColor, 0.65))
    cometGrad.addColorStop(0.82, rgbaStr(root.accentColor, 1.0))
    cometGrad.addColorStop(1.0, "rgba(255,255,255,0.98)")

    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    ctx.lineWidth = strokeW * 1.15
    ctx.strokeStyle = cometGrad
    ctx.stroke()
    ctx.restore()

    // 4. Accent halo behind the bright white spark dot
    var dotR = Math.max(1.25, s * 0.11)
    ctx.beginPath()
    ctx.arc(headX, headY, dotR * 1.75, 0, Math.PI * 2)
    ctx.fillStyle = rgbaStr(root.accentColor, 0.45)
    ctx.fill()

    // 5. Crisp white spark head dot
    ctx.beginPath()
    ctx.arc(headX, headY, dotR, 0, Math.PI * 2)
    ctx.fillStyle = "#ffffff"
    ctx.fill()
  }
}
