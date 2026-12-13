# RR Studio Pro – build kit

RR Studio Pro is RR Infratech Solutions' professional music studio for Windows and Linux
(Mac planned). It is built on **Ardour 9.11**, a professional open-source recording studio, and
rebranded and set up to work like Studio One.

## What you get

| Area | Included |
|---|---|
| Recording | Unlimited audio and MIDI tracks, loop recording and comping takes, punch in/out, up to 32-bit float / 192 kHz |
| Editing | Split, trim, fades, crossfades, time-stretch, quantize, piano roll, step entry, markers, ranges |
| Mixing | Mixer with plugin inserts, sends, buses, VCAs, full automation, sidechain |
| Indian instruments | **RR Indian Sound Library**: sitar, veena, sarod, santoor, tanpura, tumbi, ektara, bansuri, shehnai, nadaswaram, harmonium, sarangi, plus an Indian percussion kit (tabla bols, dholak, mridangam, dhol, chende, ghatam, kanjira, manjira, ghungroo, taali). Load the `.sfz` files into the sfizz sampler |
| Instruments | General MIDI synth (piano, strings, brass, drums…), ACE synth, AVL acoustic drum kits, setBfree organ; **RR Sound Library.sf2**: sitar, veena, sarod, santoor, tanpura, tumbi, ektara, bansuri, shehnai, nadaswaram, harmonium, sarangi, violin, cello, flute, choir + Indian percussion kit (plays in the built-in ACE Fluid Synth); Sound Pack: Surge XT, Dexed |
| Effects | EQ, compressor, gate, reverb, delay, limiter, tuner, **x42 Autotune**; Sound Pack: Dragonfly Reverb (hall, room, plate, early reflections) |
| Plugins | VST3, VST2, LV2 (and AU on Mac) |
| Audio drivers | ASIO, WASAPI, JACK on Windows; ALSA, PulseAudio, JACK on Linux |
| Mastering & export | Loudness analysis (EBU R128), normalise, export WAV, FLAC, MP3, OGG, stems |
| Look & keys | RR Studio Pro name, logo, splash screen, blue-grey dark theme; Studio One-style shortcuts (below) |

### Studio One-style shortcuts
Space play/stop · Numpad * record · C metronome · Alt+X split · D duplicate · Q quantize ·
T add tracks · F3 mixer · Ctrl+E export mixdown · L loop · Ctrl+Z undo.
(4 Ardour shortcuts that clashed were removed: Quick Export, Visual state 3, and the cut and time-stretch mouse modes. Those tools still work from the menus.)

## Build it (one time, about 15 minutes of your time)

1. Create a free account at github.com if you don't have one.
2. Create a new repository named `rr-studio-pro` and upload everything in this folder
   (or ask Claude to push it once GitHub is connected in claude.ai → Settings → Connectors).
3. Open the repository → **Actions** → **Build RR Studio Pro** → **Run workflow**.
4. Wait: Linux takes about 1 hour. Windows takes 2–3 hours the first time, because it compiles all
   of Ardour's libraries, and about 1 hour after that.
5. Download the results from the finished run: `RRStudioPro-…-w64-Setup.exe` and
   `RRStudioPro-…-linux-x86_64.tar.xz`.
6. To publish a version, create a tag such as `v1.0.0`. GitHub then makes a Release page with both
   installers attached.

GitHub Actions minutes are free for public repositories. That suits this project, because the
source must be public anyway (see below).

## Using the Indian instruments
Add a MIDI track and choose the **sfizz** instrument. In sfizz, load a file from the Indian sounds
folder (Windows: `C:\Program Files\RRStudioPro\share\soundpack\indian`; Linux:
`/opt/RRStudioPro/share/soundpack/indian`), for example `sitar.sfz` or `indian_percussion.sfz`.
The percussion kit uses notes 60–82; the note list is at the top of `indian_percussion.sfz`.
Samples cover C2–C6 (one every 3 semitones). Each sampled note lasts about 3–5 seconds, so very long held notes fade out.

## Licence: what you must do (GPL)

- You **may** sell RR Studio Pro, put your name and logo on it, and support it commercially.
- You **must** give every customer the complete source code: keep this repository public and link it
  from your website and the About box.
- You **must not** call it "Ardour", or suggest it is made by the Ardour developers or by PreSonus/Fender.
- Bundled plugins keep their own open-source licences, listed in `share/soundpack/licenses` after
  install. Harrison XT and commercial x42 plugins are deliberately **not** included, because their
  licences don't allow redistribution.
- RR Studio Pro is not a copy of Studio One. It has its own code, artwork and sounds, and only follows
  common studio workflows and shortcuts.

## Files

- `rrkit.conf`: name, version and Ardour release used
- `branding/`: logo, app icons (PNG, ICO, ICNS), splash screens
- `scripts/rrpatch.py`: applies name, artwork, theme, shortcuts and installer changes, and stops with
  an error if Ardour's source has changed in a way it doesn't expect
- `scripts/build-linux.sh`: Linux build (Ubuntu 24.04)
- `scripts/build-windows.sh`, `scripts/package-windows.sh`, `installer/`, `launcher/`: Windows build with MSYS2, RR launcher and Setup.exe
- `scripts/fetch-plugins.sh`: downloads the Sound Pack plugins from their official releases
- `sounds/indian/`: RR Sound Library: 13 Indian instruments + violin, cello, flute, choir (17 SFZ instruments, 294 FLAC samples, 29 MB)
- `tests/verify-kit.sh`: 38 quick checks that run before every build
- `.github/workflows/build.yml`: the automatic build

## Status

- Checked here against the real Ardour 9.11 source: branding, theme, shortcuts (compiled with
  Ardour's own tool), installer script and the rendered installer text (38/38 checks pass).
- Not yet run: the full compile and the Sound Pack downloads. These need GitHub's build servers.
  The first run's log will confirm them. If a step fails, send Claude the log and it will fix the kit.
- Mac: Ardour's Mac build needs Apple code-signing (a paid Apple developer account). It isn't
  automated yet.

## Playing the Indian instruments
1. Add a MIDI track and choose **ACE Fluid Synth** as its instrument.
2. In the plug-in window, load `RR Sound Library.sf2` from the `share\soundpack` folder of RR Studio Pro
   (Windows: `C:\Program Files\RR Studio Pro\share\soundpack`; Linux: `/opt/RRStudioPro/share/soundpack`).
3. Pick the instrument by program number: 0 Sitar, 1 Veena, 2 Sarod, 3 Santoor, 4 Tanpura, 5 Tumbi,
   6 Ektara, 7 Bansuri, 8 Shehnai, 9 Nadaswaram, 10 Harmonium, 11 Sarangi, 12 Violin, 13 Cello,
   14 Flute, 15 Choir. The Indian percussion kit is bank 128, program 0 (notes 60–82: tabla, dholak,
   mridangam, dhol, chende, ghatam, kanjira, manjira, ghungroo, taali).
