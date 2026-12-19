.pragma library

// Neutral presentation palette for the built-in Liquid Glass appearance.
// The default "omarchy" appearance derives every color from the active theme;
// these neutral glass fills are only used when Liquid Glass is selected.
// Accents, warnings, urgent states and text all stay on the active Omarchy
// theme roles (see Service.accentColor), so only the glass material changes.

var LIQUID_DARK = {
  mode: "dark",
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
  dimAlpha: 0.66
}

var LIQUID_LIGHT = {
  mode: "light",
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
  dimAlpha: 0.62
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
