<div align="center">

# Now Playing

**What's playing, and the controls for it, one click from the Omarchy bar.**

Cover art, track details, a live visualizer, a seekable track bar and full transport controls for whatever app is playing.

[Install](#installation) · [Features](#features) · [Usage](#usage) · [Development](#development)

</div>

![The Now Playing panel open under its bar button](docs/images/bar.png)

Now Playing doesn't play music itself. It shows and controls whichever player is running, such as Spotify, a browser tab or mpv, through MPRIS. A single music-note button on the bar opens the panel, which follows your Omarchy theme's colors, fonts and motion.

## Features

- **Source at a glance:** the playing app's name and icon. Omarchy's Papercraft app icons are used when available, then your icon theme.
- **Cover art:** large, rounded album art next to the title, artist and album.
- **Visualizer:** spectrum bars in your theme's accent color, drawn under the track details while music plays. It needs [`cava`](https://github.com/karlstav/cava) and hides itself when cava isn't installed.
- **Track bar:** elapsed and total time, and click or drag to seek in players that support it.
- **Transport controls:** shuffle, previous / restart, play / pause, next and repeat. Repeat cycles through off, repeat all and repeat one. Shuffle and repeat light up when on, and hide for players that don't support them.
- **Multiple players:** pick which player to control when more than one is running.
- **Native integration:** keeps Omarchy's media hotkeys and player detection.

## Installation

You need an Omarchy version with the Quickshell shell and `omarchy plugin` commands, and a player that exposes MPRIS (Spotify and most Linux media players do).

Optional:

- `cava` for the visualizer: `sudo pacman -S cava`.
- Python 3 (`python` on Arch) to load cover art stored as local files. It uses only the standard library. Without it, local art falls back to the music-note icon.

```bash
omarchy plugin add https://github.com/thecalamityjoe87/omarchy-now-playing.git --enable
```

Choose a bar section when prompted.

The manifest registers `thecalamityjoe87.now-playing`, a clone of the built-in `omarchy.media` service. Enabling it replaces the stock media plugin while keeping Omarchy's media hotkeys and player detection.

> **Already have a local `thecalamityjoe87.now-playing` folder?** Move it outside `~/.config/omarchy/plugins/` before installing. The installer refuses duplicate plugin IDs.

## Usage

![Now Playing showing cover art, visualizer, track bar and controls](docs/images/now-playing.png)

- Click the music-note button to open or close the panel. Click outside it or press **Escape** to close it.
- **Previous** restarts the track after its first three seconds and goes to the previous track near the start. Players that can't seek use their own Previous action.
- Click or drag the track bar to jump within the track.
- **Shuffle** and **Repeat** change the player's own settings, so they stay in sync with the player's window.
- When several players are running, pick one from the list at the bottom of the panel.
- The visualizer runs `cava` only while the panel is open and music is playing.

### Cover art

- **Local files** (`file:///` URLs) go through a helper that only accepts regular PNG and JPEG files up to 8 MiB, at most 8192 px per side and 16 megapixels, within three seconds. Qt receives the image bytes, never the player's path. See [docs/validation.md](docs/validation.md).
- **Remote art** (`https://` URLs, as Spotify sends) is loaded by Qt directly from the address the player gives, which means a network request each time the panel shows a new track. Other schemes, pipes, devices and failed loads show the music-note fallback.

## Update or disable

```bash
omarchy plugin update thecalamityjoe87.now-playing
omarchy plugin disable thecalamityjoe87.now-playing
```

## Removal

```bash
omarchy plugin remove thecalamityjoe87.now-playing
```

This deletes the installed directory. If the plugin was enabled, Omarchy restores the built-in media plugin; you can also enable it yourself:

```bash
omarchy plugin enable omarchy.media
```

## Development

```bash
omarchy plugin validate .
node --test tests/*.test.js
python -B -m unittest discover -s tests -v
python -B tests/run_integration.py
```

| File | Role |
|------|------|
| `MusicWidget.qml` | Bar button and panel layout |
| `MediaControl.qml` | Round transport and toggle buttons |
| `Visualizer.qml`, `cava.conf` | Spectrum bars fed by cava's raw output |
| `Playback.js` | Previous/restart, seeking checks, time formatting |
| `Artwork.qml`, `artwork_loader.py` | Cover art loading |
| `Service.qml`, `MediaModel.js` | Player selection and playback, derived from [Omarchy's media plugin](https://github.com/basecamp/omarchy) |

The `omarchy.clonedFrom` manifest field must stay `omarchy.media`: it gives the plugin access to Omarchy's media service.

The integration test needs a running Wayland session and Omarchy's UI components. It uses a disposable Quickshell configuration and doesn't touch the installed plugin or desktop settings. English strings are in `i18n/en.json`; other languages can add catalogs with the same keys.

Like other cloned plugins, edits apply after `omarchy restart shell`.

## Credits

Forked from [Omarchy Audio Control](https://github.com/wfoyt/Omarchy-Audio-Control) by wfo.

## License

MIT. See [LICENSE](LICENSE). The media service and model include code derived from Omarchy, copyright David Heinemeier Hansson.
