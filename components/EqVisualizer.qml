import QtQuick
import qs.Commons
import qs.Commons as Commons

// Centered cava-style mirrored spectrum bars. Real audio bands come from the
// helper's monitor capture; when silent/unavailable the bars rest at baseline.
// Motion stops for Style.reduceMotion.
Item {
  id: root
  property bool active: false
  property color tint: Commons.Color.accent
  property real intensity: 0.55
  property var bands: []
  property int bandCount: 24
  readonly property bool animate: active && !Style.reduceMotion
  property var levels: []
  property double lastTickMs: 0

  function resetLevels() {
    var out = []
    for (var i = 0; i < root.bandCount; i++) out.push(0)
    root.levels = out
    if (eqCanvas) eqCanvas.requestPaint()
  }

  function stepLevels(nowMs) {
    if (!root.active || !root.animate) return false
    var dt = root.lastTickMs > 0 ? Math.min(0.12, Math.max(0.008, (nowMs - root.lastTickMs) / 1000)) : 0.033
    root.lastTickMs = nowMs
    var arr = root.levels && root.levels.length === root.bandCount ? root.levels.slice() : []
    while (arr.length < root.bandCount) arr.push(0)
    var changed = false
    var bands = root.bands
    for (var i = 0; i < root.bandCount; i++) {
      var target = 0
      if (bands && i < bands.length) {
        var raw = Number(bands[i])
        if (isFinite(raw)) target = Math.max(0, Math.min(1, raw / 100))
      }
      var cur = Number(arr[i]) || 0
      var speed = target > cur ? 13.0 : 5.2
      var next = cur + (target - cur) * (1 - Math.exp(-speed * dt))
      if (Math.abs(next - target) < 0.003) next = target
      if (Math.abs(next - cur) > 0.0005) changed = true
      arr[i] = next
    }
    root.levels = arr
    return changed
  }

  onActiveChanged: {
    if (!active) {
      resetLevels()
      lastTickMs = 0
    }
    if (eqCanvas) eqCanvas.requestPaint()
  }
  onBandsChanged: {
    if (!animate && eqCanvas) eqCanvas.requestPaint()
  }
  onIntensityChanged: if (eqCanvas) eqCanvas.requestPaint()
  onTintChanged: if (eqCanvas) eqCanvas.requestPaint()
  onWidthChanged: if (eqCanvas) eqCanvas.requestPaint()
  onHeightChanged: if (eqCanvas) eqCanvas.requestPaint()
  onBandCountChanged: resetLevels()

  Component.onCompleted: {
    resetLevels()
    lastTickMs = Date.now()
  }

  Timer {
    interval: 33
    repeat: true
    running: root.animate
    onTriggered: {
      if (root.stepLevels(Date.now())) eqCanvas.requestPaint()
    }
  }

  Canvas {
    id: eqCanvas
    anchors.fill: parent
    opacity: root.active ? 1 : 0

    Behavior on opacity {
      NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
    }

    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      if (!root.active) return
      var w = width
      var h = height
      if (w <= 1 || h <= 1) return

      var n = Math.max(1, root.bandCount)
      var bars = n * 2
      var pad = Math.max(1, Style.space(2))
      var gap = Math.max(2, Math.min(Style.space(4), w / 190))
      var bw = Math.max(2, Math.min(Style.space(6), (w - pad * 2 - gap * (bars - 1)) / bars))
      var centerX = w / 2
      var baseY = h - pad
      var maxH = Math.max(Style.space(6), h - pad * 2)
      var power = Math.max(0, Math.min(1, root.intensity))
      var amplitude = 0.55 + 0.45 * power
      var tint = root.tint

      function rgba(color, alpha) {
        return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
          + Math.round(color.b * 255) + "," + alpha + ")"
      }

      var grad = ctx.createLinearGradient(0, baseY, 0, baseY - maxH)
      grad.addColorStop(0, rgba(tint, 0.34))
      grad.addColorStop(0.55, rgba(tint, 0.68))
      grad.addColorStop(1, rgba(tint, 1.0))

      var levels = root.levels
      var reduceMotion = !root.animate
      for (var i = 0; i < n; i++) {
        var lvl = reduceMotion ? 0 : (levels && i < levels.length ? Number(levels[i]) || 0 : 0)
        lvl = Math.max(0, Math.min(1, lvl))
        var barH = Math.max(Style.space(2), maxH * (0.055 + 0.945 * Math.pow(lvl, 0.85)) * amplitude)
        var topY = baseY - barH
        var leftX = centerX - bw - i * (bw + gap)
        var rightX = centerX + i * (bw + gap)
        ctx.globalAlpha = 0.42 + 0.58 * Math.pow(lvl, 0.65)
        ctx.fillStyle = grad
        ctx.fillRect(leftX, topY, bw, barH)
        ctx.fillRect(rightX, topY, bw, barH)
      }
      ctx.globalAlpha = 1
    }
  }
}
