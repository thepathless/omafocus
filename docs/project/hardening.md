# OmaFocus Room hardening

| # | Behavior | Check | Threshold | Status | Evidence |
|---|---|---|---|---|---|
| 1 | Timer math handles start, pause, reset, skip, completion, long breaks and day rollover | `node --test tests/model.test.mjs` | 16/16 pass | green | local run 2026-12-16 |
| 2 | Malformed state file is normalized and task text is sanitized/capped | `node --test tests/model.test.mjs` | normalize/setTask tests pass | green | local run 2026-12-16 |
| 3 | Plugin manifest passes Omarchy validation | `omarchy plugin validate .` | exit 0 | green | local run 2026-12-16 |
| 4 | Bar widget renders at the right size with no QML errors | `omarchy agent look plugin . --out /tmp/omafocus-bar.png` | 27x26, no problems | green | local run 2026-12-16 |
| 5 | Overlay renders theme-native focus room | offscreen preview harness screenshot | 1280x800, no QML errors | green | local run 2026-12-16, preview.png |
| 6 | All dynamic Text elements use PlainText and no hardcoded hex palette | `node --test tests/qa.test.mjs` | pass | green | local run 2026-12-16 |
| 7 | Bar and overlay share state without a timer running while idle | `node --test tests/qa.test.mjs`, preview harness | pass | green | local run 2026-12-16 |
