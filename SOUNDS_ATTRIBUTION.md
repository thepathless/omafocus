# Sounds attribution

All 16 loops in `sounds/` are bundled offline with OmaFocus. Every file is a
44.1 kHz stereo OGG Vorbis loop, re-encoded locally with ffmpeg. All loops are
loudness-normalised to -21 LUFS integrated (peak-limited near -1 dBFS) so every sound starts at the same perceived level. The new and replaced
loops were trimmed to a 28-second excerpt with a 2-second seamless
end-to-start crossfade. No network access is used at runtime.

| File | Sound | Author | License | Source |
|---|---|---|---|---|
| `birds.ogg` | Birds | kvgarlic (edit: Porrumentzio) | CC0 | https://freesound.org/people/kvgarlic/sounds/156826/ (from https://github.com/xshubhamg/omafocus/blob/main/sounds/birds.ogg) |
| `boat.ogg` | Boat | Falcet (edit: Porrumentzio) | CC0 | https://freesound.org/people/Falcet/sounds/439365/ (from https://github.com/xshubhamg/omafocus/blob/main/sounds/boat.ogg) |
| `cafe.ogg` | Coffee Shop | stephan | Public Domain | https://soundbible.com/1664-Restaurant-Ambiance.html (from https://github.com/xshubhamg/omafocus/blob/main/sounds/coffee-shop.ogg) |
| `chimes.ogg` | Wind chimes | giddster | CC0 | https://freesound.org/people/giddster/sounds/437337/ (from https://github.com/graphoflife/meditation-sounds/blob/main/sounds/chimes.mp3) |
| `fireplace.ogg` | Fireplace | ezwa | Public Domain | https://soundbible.com/1543-Fireplace.html (from https://github.com/xshubhamg/omafocus/blob/main/sounds/fireplace.ogg) |
| `forest.ogg` | Forest | NickTayloe | CC0 | https://freesound.org/people/NickTayloe/sounds/830253/ (from https://github.com/CameronBrooks11/longquiet release `audio-2026.10.15`, `forest.mp3`) |
| `guitar.ogg` | Classical guitar (Conde Claros, Alonso Mudarra) | Stefan Nesyba | CC0 | https://imslp.org/wiki/Conde_claros_(Mudarra,_Alonso) (from https://github.com/CameronBrooks11/longquiet release `audio-2026.10.15`, `mudarra-conde-claros.mp3`) |
| `ocean.ogg` | Ocean (Baltic Sea II - Zingst/Germany) | pulswelle | CC0 | https://freesound.org/people/pulswelle/sounds/667010/ (from https://github.com/CameronBrooks11/longquiet release `audio-2026.10.15`, `ocean.mp3`) |
| `piano.ogg` | Piano (Chopin, Nocturne in E-flat major, Op. 9 No. 2) | Frédéric Chopin, played by Frank Levy | CC0 | https://archive.org/details/musopen-chopin-complete-works-flac (from https://github.com/CameronBrooks11/longquiet release `audio-2026.10.15`, `nocturne-op9-2.mp3`) |
| `rain.ogg` | Rainstorm | Valerie-Vivegnis | CC0 | https://freesound.org/people/Valerie-Vivegnis/sounds/759545/ (from https://github.com/CameronBrooks11/longquiet release `audio-2026.10.15`, `rain.mp3`) |
| `stream.ogg` | Stream | gluckose | CC0 | https://freesound.org/people/gluckose/sounds/333987/ (from https://github.com/xshubhamg/omafocus/blob/main/sounds/stream.ogg) |
| `summer-night.ogg` | Summer night | Lisa Redfern | Public Domain | https://soundbible.com/2083-Crickets-Chirping-At-Night.html (from https://github.com/xshubhamg/omafocus/blob/main/sounds/summer-night.ogg) |
| `thunderstorm.ogg` | Thunderstorm (Storm) | Digifish music (edit: Porrumentzio) | CC BY | https://freesound.org/people/digifishmusic/sounds/41739/ (from https://github.com/rafaelmardojai/blanket/blob/master/data/resources/sounds/storm.ogg) |
| `wind.ogg` | Wind | felix.blume (edit: Porrumentzio) | CC0 | https://freesound.org/people/felix.blume/sounds/217506/ (from https://github.com/xshubhamg/omafocus/blob/main/sounds/wind.ogg) |
| `lofi-study.ogg` | Lofi study (Stacks of Quiet Hours) | Open Lo-Fi (btahir) | CC0 | https://github.com/btahir/open-lofi (track `stacks-of-quiet-hours.mp3` from release `v1.0.0` `openlofi.zip`) |
| `lofi-night.ogg` | Lofi night (Terminal Rain) | Open Lo-Fi (btahir) | CC0 | https://github.com/btahir/open-lofi (track `terminal-rain.mp3` from release `v1.0.0` `openlofi.zip`) |

## Verification notes

- The original eight recordings match
  [Blanket's `SOUNDS_LICENSING.md`](https://github.com/rafaelmardojai/blanket/blob/master/SOUNDS_LICENSING.md)
  and
  [`xshubhamg/omafocus`'s `SOUNDS_ATTRIBUTION.md`](https://github.com/xshubhamg/omafocus/blob/main/SOUNDS_ATTRIBUTION.md).
- New recordings come from
  [CameronBrooks11/longquiet's `sounds/CREDITS.md`](https://github.com/CameronBrooks11/longquiet/blob/main/sounds/CREDITS.md)
  and
  [graphoflife/meditation-sounds's `CREDITS.md`](https://github.com/graphoflife/meditation-sounds/blob/main/CREDITS.md).
- All bundled recordings are CC0/Public Domain except `thunderstorm.ogg`, which is CC BY (Digifish music, edit Porrumentzio) and is attributed above; no CC BY-SA files are used.
- New loops: 28-second excerpts with 2-second crossfades for lofi tracks; thunderstorm is a 23.5-second excerpt of the 25.7-second Blanket storm loop with crossfade; all normalized to -21 LUFS integrated with peak limiting.

## Interface cue sounds

Four short cues under `sounds/cues/` are bundled for timer/task/break events.
They are mono 44.1 kHz OGG Vorbis re-encoded locally with ffmpeg and gain-adjusted
to about -20 LUFS integrated (peak-limited), derived from
[`akx/Notifications`](https://github.com/akx/Notifications), whose README offers a
dual license of CC Attribution 3.0 or CC0 Public Domain (used here under **CC0**;
credit is not required and is given with thanks).

| File | Event | Original (`OGG/`) | Author | License | Source |
|---|---|---|---|---|---|
| `sounds/cues/focus-start.ogg` | Total Timer starts | `Glass.ogg` | akx | CC0 (dual CC-BY 3.0 / CC0) | https://github.com/akx/Notifications/blob/master/OGG/Glass.ogg |
| `sounds/cues/pomodoro-start.ogg` | Pomodoro focus starts | `Chord.ogg` | akx | CC0 (dual CC-BY 3.0 / CC0) | https://github.com/akx/Notifications/blob/master/OGG/Chord.ogg |
| `sounds/cues/task-done.ogg` | Task ticked done | `Polite.ogg` | akx | CC0 (dual CC-BY 3.0 / CC0) | https://github.com/akx/Notifications/blob/master/OGG/Polite.ogg |
| `sounds/cues/break-start.ogg` | Pomodoro break begins | `Calm.ogg` | akx | CC0 (dual CC-BY 3.0 / CC0) | https://github.com/akx/Notifications/blob/master/OGG/Calm.ogg |

`ethan-k/pomodoro-cli` was also checked: it bundles the same `Glass`, `Polite`
and `Calm` tones for session start/break cues and credits `akx/Notifications`
under CC0. `Calinou/kenney-ui-audio` (Kenney UI Audio, CC0) is a clean
alternative source for clickier UI confirmation tones. No new packages are
required: cues play through the existing `/usr/bin/pw-play` used by the
completion chime; no network access is used at runtime.
