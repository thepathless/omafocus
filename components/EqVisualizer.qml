import QtQuick
import qs.Commons
import qs.Commons as Commons

// Ambient radial equalizer + "cover" disc behind the timer and commitment lock.
// It is a visual vibe, not a microphone analyser; motion stops with Style.reduceMotion.
Item {
  id: root
  property bool active: false
  property color tint: Commons.Color.accent
  property real intensity: 0.55
  property real centerYOffset: 0
  property real phase: 0
  readonly property bool animate: active && !Style.reduceMotion

  onActiveChanged: {
    if (!active) root.phase = 0
    eqCanvas.requestPaint()
  }
  onIntensityChanged: eqCanvas.requestPaint()
  onTintChanged: eqCanvas.requestPaint()
  onWidthChanged: eqCanvas.requestPaint()
  onHeightChanged: eqCanvas.requestPaint()

  Timer {
    interval: 45
    repeat: true
    running: root.animate
    onTriggered: {
      root.phase += 0.055
      eqCanvas.requestPaint()
    }
  }

  Canvas {
    id: eqCanvas
    anchors.fill: parent
    opacity: root.active ? 1 : 0

    Behavior on opacity {
      NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic }
    }

    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      if (!root.active) return
      var w = width
      var h = height
      if (w <= 1 || h <= 1) return
      var cx = w / 2
      var cy = h / 2 + root.centerYOffset
      var minSide = Math.min(w, h)
      var power = Math.max(0, Math.min(1, root.intensity))
      var tint = root.tint
      var fg = Commons.Color.foreground
      function rgba(color, alpha) {
        return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
          + Math.round(color.b * 255) + "," + alpha + ")"
      }
      var pulse = 0.5 + 0.5 * Math.sin(root.phase * 0.7)
      var discR = minSide * (0.305 + 0.004 * pulse)

      // Soft cover glow
      var glow = ctx.createRadialGradient(cx, cy, discR * 0.1, cx, cy, discR * 1.55)
      glow.addColorStop(0, rgba(tint, 0.055 + 0.055 * power))
      glow.addColorStop(0.55, rgba(tint, 0.02 + 0.025 * power))
      glow.addColorStop(1, rgba(tint, 0))
      ctx.fillStyle = glow
      ctx.fillRect(0, 0, w, h)

      // Cover disc and concentric rings
      ctx.beginPath()
      ctx.arc(cx, cy, discR, 0, Math.PI * 2)
      ctx.fillStyle = rgba(tint, 0.018 + 0.022 * power)
      ctx.fill()
      ctx.strokeStyle = rgba(fg, 0.07)
      ctx.lineWidth = Math.max(1, minSide * 0.0014)
      ctx.stroke()

      for (var ring = 1; ring <= 4; ring++) {
        ctx.beginPath()
        ctx.arc(cx, cy, discR * (0.42 + ring * 0.145), 0, Math.PI * 2)
        ctx.strokeStyle = rgba(fg, 0.035 + 0.01 * ring)
        ctx.lineWidth = Math.max(1, minSide * 0.0009)
        ctx.stroke()
      }

      // Slow rotating arcs on the cover
      for (var a = 0; a < 3; a++) {
        var start = root.phase * (0.35 + a * 0.12) + a * 2.1
        var span = 0.55 + 0.25 * Math.sin(root.phase * 0.8 + a)
        ctx.beginPath()
        ctx.arc(cx, cy, discR * (0.67 + a * 0.115), start, start + span)
        ctx.strokeStyle = rgba(tint, 0.08 + 0.06 * power)
        ctx.lineWidth = Math.max(1, minSide * 0.0012)
        ctx.stroke()
      }

      // Radial equalizer bars around the cover
      var bars = 72
      var baseR = discR * 1.055
      ctx.lineCap = "round"
      var lineW = Math.max(2, minSide * 0.0042)
      for (var i = 0; i < bars; i++) {
        var ang = (i / bars) * Math.PI * 2 - Math.PI / 2
        var wave = 0.5 + 0.5 * Math.sin(i * 1.31 + root.phase * 1.75)
        var wave2 = 0.5 + 0.5 * Math.sin(i * 0.47 - root.phase * 1.05 + 1.2)
        var energy = Math.pow(wave * 0.65 + wave2 * 0.35, 1.7)
        var len = minSide * (0.008 + 0.072 * energy * (0.35 + 0.65 * power))
        var inner = baseR
        var outer = baseR + len
        var x1 = cx + Math.cos(ang) * inner
        var y1 = cy + Math.sin(ang) * inner
        var x2 = cx + Math.cos(ang) * outer
        var y2 = cy + Math.sin(ang) * outer
        ctx.beginPath()
        ctx.moveTo(x1, y1)
        ctx.lineTo(x2, y2)
        ctx.strokeStyle = rgba(tint, 0.10 + 0.34 * energy * (0.4 + 0.6 * power))
        ctx.lineWidth = lineW
        ctx.stroke()
      }

      // Subtle outer halo ring
      ctx.beginPath()
      ctx.arc(cx, cy, baseR + minSide * 0.012, 0, Math.PI * 2)
      ctx.strokeStyle = rgba(fg, 0.035)
      ctx.lineWidth = Math.max(1, minSide * 0.001)
      ctx.stroke()
    }
  }
}
