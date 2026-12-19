import QtQuick
import qs.Commons

// Liquid Glass surface finish: real transparency comes from the low-alpha
// surface fill plus Hyprland's layer blur/refraction behind this layer. This
// Canvas only adds transparent specular sheen, edge depth and subtle spectral
// rim highlights, so the live desktop stays visible through the glass.
Item {
  id: root
  property var service: null
  property real strength: 1
  readonly property bool active: service ? service.liquidGlass === true : false

  Canvas {
    id: sheen
    anchors.fill: parent
    visible: root.active
    opacity: root.active ? Math.max(0.35, Math.min(1.25, root.strength)) : 0
    property bool light: root.service ? root.service.lightMode === true : false
    property color blue: root.service ? root.service.glassBlue : "transparent"
    property color indigo: root.service ? root.service.glassIndigo : "transparent"
    property color purple: root.service ? root.service.glassPurple : "transparent"
    property color cyan: root.service ? root.service.glassCyan : "transparent"
    property color pink: root.service ? root.service.glassPink : "transparent"
    property color rim: root.service ? root.service.glassRim : "transparent"
    property bool active: root.active

    onActiveChanged: requestPaint()
    onLightChanged: requestPaint()
    onBlueChanged: requestPaint()
    onIndigoChanged: requestPaint()
    onPurpleChanged: requestPaint()
    onCyanChanged: requestPaint()
    onPinkChanged: requestPaint()
    onRimChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      if (!root.active || width <= 1 || height <= 1) return

      function rgba(color, alpha) {
        return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
          + Math.round(color.b * 255) + "," + alpha + ")"
      }
      function glow(cx, cy, radius, color, alpha) {
        var g = ctx.createRadialGradient(cx, cy, 0, cx, cy, radius)
        g.addColorStop(0, rgba(color, alpha))
        g.addColorStop(0.5, rgba(color, alpha * 0.4))
        g.addColorStop(1, rgba(color, 0))
        ctx.fillStyle = g
        ctx.fillRect(cx - radius, cy - radius, radius * 2, radius * 2)
      }

      var isLight = sheen.light
      var r = Math.sqrt(width * width + height * height)
      // Specular light from the upper-left: only a gentle reflection, the
      // center stays clear so the actual desktop behind remains readable.
      glow(width * 0.08, height * 0.02, r * 0.62, rim, isLight ? 0.34 : 0.13)
      glow(width * 0.96, height * 0.98, r * 0.42, rim, isLight ? 0.20 : 0.055)

      // Diagonal glass reflection.
      var sweep = ctx.createLinearGradient(0, 0, width * 0.9, height * 0.9)
      sweep.addColorStop(0, rgba(rim, isLight ? 0.30 : 0.085))
      sweep.addColorStop(0.24, rgba(rim, isLight ? 0.06 : 0.015))
      sweep.addColorStop(0.55, rgba(rim, 0))
      sweep.addColorStop(1, rgba(rim, isLight ? 0.10 : 0.03))
      ctx.fillStyle = sweep
      ctx.fillRect(0, 0, width, height)

      // Soft inner depth along the lower-right rim.
      var depth = ctx.createLinearGradient(width, height, width * 0.55, height * 0.55)
      depth.addColorStop(0, rgba(Qt.rgba(0, 0, 0, 1), isLight ? 0.08 : 0.16))
      depth.addColorStop(1, rgba(Qt.rgba(0, 0, 0, 1), 0))
      ctx.fillStyle = depth
      ctx.fillRect(0, 0, width, height)

      // Thin iridescent lens edges (chromatic dispersion at the glass rim).
      var edge = Math.max(1, Math.min(2, Style.space(1.5)))
      ctx.save()
      ctx.lineCap = "round"
      var defs = [
        [0.00, 0.12, blue, 0.30],
        [0.02, 0.42, cyan, 0.24],
        [0.10, 0.72, purple, 0.20],
        [0.14, 0.94, pink, 0.22]
      ]
      for (var i = 0; i < defs.length; i++) {
        ctx.beginPath()
        ctx.strokeStyle = rgba(defs[i][2], (isLight ? 0.55 : 0.20) * defs[i][3] / 0.24)
        ctx.lineWidth = edge
        ctx.moveTo(width * defs[i][1], height * defs[i][0] + 1.5)
        ctx.bezierCurveTo(width * 0.58, height * 0.01, width * 0.82, height * 0.03, width * (0.99 - defs[i][0]), height * (0.10 + defs[i][1] * 0.5))
        ctx.stroke()
      }
      ctx.restore()

      // Bright top rim highlight.
      var rimGrad = ctx.createLinearGradient(0, 0, 0, Math.max(Style.space(20), height * 0.14))
      rimGrad.addColorStop(0, rgba(rim, isLight ? 0.65 : 0.26))
      rimGrad.addColorStop(1, rgba(rim, 0))
      ctx.fillStyle = rimGrad
      ctx.fillRect(0, 0, width, Math.max(Style.space(20), height * 0.14))
    }
  }
}
