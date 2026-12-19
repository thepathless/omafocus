.pragma library

// Presentation palette for the built-in Liquid Glass appearance. The default
// "omarchy" appearance still derives every color from the active theme; these
// values are only used when the user explicitly selects Liquid Glass.
// Dark/light values follow macOS system colors and the Omaglass palette.

var LIQUID_DARK = {
  mode: "dark",
  accent: "#0a84ff",
  foreground: "#f5f5f7",
  background: "#1c1c1e",
  base: "#0b1024",
  panel: "#ffffff",
  panelAlpha: 0.10,
  panelBorder: "#ffffff",
  panelBorderAlpha: 0.24,
  rim: "#ffffff",
  rimAlpha: 0.48,
  faintAlpha: 0.16,
  dimAlpha: 0.66,
  red: "#ff453a",
  yellow: "#ffd60a",
  blue: "#0a84ff",
  indigo: "#5e5ce6",
  purple: "#bf5af2",
  cyan: "#64d2ff",
  pink: "#ff375f"
}

var LIQUID_LIGHT = {
  mode: "light",
  accent: "#007aff",
  foreground: "#1d1d1f",
  background: "#f5f5f7",
  base: "#e8f0ff",
  panel: "#ffffff",
  panelAlpha: 0.34,
  panelBorder: "#ffffff",
  panelBorderAlpha: 0.86,
  rim: "#ffffff",
  rimAlpha: 0.92,
  faintAlpha: 0.13,
  dimAlpha: 0.62,
  red: "#d70015",
  yellow: "#9a5b00",
  blue: "#007aff",
  indigo: "#5856d6",
  purple: "#af52de",
  cyan: "#32ade6",
  pink: "#ff2d55"
}

function isLiquid(name) {
  return name === "liquid-glass"
}

function palette(name, light) {
  if (!isLiquid(name)) return null
  return light ? LIQUID_LIGHT : LIQUID_DARK
}

function fontFamily(name) {
  return isLiquid(name) ? "Liberation Sans" : ""
}
