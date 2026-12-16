<div align="center">
  <img src="assets/banner-rev1.png" alt="Fightcade Input Overlay — Vibecoded by EVORALPH" width="100%">
  <h1>FIGHTCADE / INPUT OVERLAY</h1>
  <p><strong>VIBECODED BY EVORALPH</strong></p>
  <p>Real-time arcade inputs for Super Street Fighter II Turbo replays and live spectating.</p>
  <p>
    <a href="https://github.com/evoralph/Fightcade-Input-Overlay/releases/latest"><img src="https://img.shields.io/github/v/release/evoralph/Fightcade-Input-Overlay?style=flat-square&label=Release&color=F7C843" alt="Latest release"></a>
    <a href="https://github.com/evoralph/Fightcade-Input-Overlay/releases/latest"><img src="https://img.shields.io/github/downloads/evoralph/Fightcade-Input-Overlay/v1.0.0/Fightcade_Input_Overlay_v1.0.0.zip?style=flat-square&label=Downloads&color=F7C843" alt="Downloads"></a>
    <img src="https://img.shields.io/badge/Platform-Windows-2479B9?style=flat-square" alt="Windows">
    <img src="https://img.shields.io/badge/Game-ST%20%2F%20SSF2X-4F657A?style=flat-square" alt="ST and SSF2X">
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-F7C843?style=flat-square" alt="MIT License"></a>
  </p>
  <p><a href="#download">Download</a> · <a href="#preview">Preview</a> · <a href="#features">Features</a> · <a href="#quick-start">Quick Start</a> · <a href="#keyboard-shortcuts">Shortcuts</a> · <a href="#support">Support</a></p>
</div>

---

## Download

**[⬇ Download the latest release](https://github.com/evoralph/Fightcade-Input-Overlay/releases/latest/download/Fightcade_Input_Overlay_v1.0.0.zip)**

Current release: **v1.0.0** | Portable Windows ZIP

Download the release asset named `Fightcade_Input_Overlay_v1.0.0.zip`, rather than GitHub's automatically generated source-code archive.

No additional software, administrator privileges, emulator patches or Training Mode modifications required. The release includes the Lua script and the source for its optional Windows PowerShell launcher.

## Preview

<p align="center">
  <img src="assets/overlay-demo.gif" alt="Animated demonstration showing both virtual arcade joysticks moving and attack buttons lighting up" width="100%">
</p>

*Demonstration rendered from the v1.0.0 Lua drawing commands with simulated inputs. It is not captured from a live match.*

Choose from four visual themes without leaving the replay:

<p align="center">
  <img src="assets/themes.png" alt="Classic Arcade, Midnight Neon, Competition and Original themes" width="100%">
</p>

## Features

| Feature | Description |
| --- | --- |
| Real-time inputs | Both players' eight-way joystick directions and six attack buttons are visualized as the emulator reports them. |
| Arcade-style controls | Staggered button rows, centered LP/MP/HP and LK/MK/HK labels, active button illumination and a short release glow. |
| Compact layout | Designed for the 384 × 224 ST game display, with a center gap for the spectator count and space around the super meters. |
| Four visual themes | Classic Arcade, Midnight Neon, Competition and Original. |
| Opacity and placement | Adjust visibility or move both panels together while watching; fully hide the overlay at 0%. |
| Persistent preferences | Theme, position and last visible opacity are saved automatically. |
| Portable launcher | Toggle the standalone script with one launcher; no permanent background service. |
| Viewer-only operation | Designed for replay and spectator sessions, not active online gameplay. |

## Quick start

1. Extract the release ZIP into a permanent folder.
2. Start an ST replay or spectate a live ST match in Fightcade.
3. Double-click **`Launch-Overlay.cmd`**.
4. The Lua window opens, runs the overlay and minimizes after confirming viewing mode.

Double-click the launcher again to stop the script. Use **Alt + 6** to temporarily hide or restore the overlay without unloading it.

Run the launcher in windowed game mode for best compatibility. Start it again when opening a new replay or spectator session.

**Optional:** Create a desktop shortcut to `Launch-Overlay.cmd` for convenient access. Keep the three runtime files together.

### Manual loading

The Windows launcher is optional:

1. While watching a supported match, open **Game → Lua Scripting → New Lua Script Window** (or press Alt + L).
2. Browse to `Input-Overlay.lua`, then click **Run**.
3. Minimize the Lua window to continue viewing. Click **Stop** or close the window to unload the script.

## Keyboard shortcuts

Press these in the Fightcade game window while the overlay is loaded.

| Shortcut | Action |
| --- | --- |
| Alt + 1 | Cycle visual themes |
| Alt + 2 | Move overlay up |
| Alt + 3 | Move overlay down |
| Alt + 4 | Move overlay left |
| Alt + 5 | Move overlay right |
| Alt + 6 | Cycle opacity |
| Alt + L | Open Fightcade's native Lua Script window |

**Opacity:** 100% → 80% → 60% → 40% → 20% → OFF → 100%.

Both panels move by one native pixel per press by default. OFF is temporary; a new session uses the last visible opacity.

## Configuration

Your preferences are saved at:

```text
%LOCALAPPDATA%\Fightcade_Input_Overlay.settings.ini
```

Stop the script before manually editing preferences. To restore defaults, delete the overlay INI and its `.bak` backup if present, then relaunch.

See [README.txt](README.txt) for advanced settings, upgrade instructions and troubleshooting.

## Compatibility

| Environment | Support |
| --- | --- |
| Fightcade 2 / FBNeo on Windows | Intended platform |
| Super Street Fighter II X (`ssf2xjr1`) | Confirmed in user testing |
| ST replays and live spectators | Confirmed in user testing |
| Other recognized ST ROM variants | Guard recognizes them; not all tested |
| Other games, active matches | Not supported |
| Linux / macOS | Windows launcher not supported; untested manual Lua compatibility |

Fightcade supports one Lua script at a time. If another Lua script is selected, the launcher requests confirmation before replacement. The original Training Mode remains installed and unchanged.

## Security and privacy

- The standalone Lua script reads game inputs via FBNeo's Lua API and draws locally; it does not inject inputs, perform gameplay automation or change game memory.
- Replay/spectator and ROM checks gate input reading. Unsupported or unconfirmed modes are blocked.
- The optional launcher uses native Windows controls in the stock Lua dialog. No DLL injection into the emulator, elevated permissions or changes to the Fightcade installation.
- No telemetry, account credentials or replay URLs are transmitted by the overlay or launcher.
- All runtime source is available in this repository, including the embedded C# window-control code within the PowerShell script.

If Windows blocks a downloaded script, review the source and see the troubleshooting notes in [README.txt](README.txt). Do not disable Windows security protections or loosen system-wide script execution policies.

## Source and development

| File | Purpose |
| --- | --- |
| [Input-Overlay.lua](Input-Overlay.lua) | Input decoding, rendering, viewer guard, hotkeys and preferences |
| [Launch-Overlay.cmd](Launch-Overlay.cmd) | Optional double-click launcher entry point |
| [Launch-Overlay.ps1](Launch-Overlay.ps1) | Windows replay detection and native Lua dialog control |
| [tests/](tests/) | Mock FBNeo regression tests |
| [CHANGELOG.md](CHANGELOG.md) | Release history |

From the repository root, with `texlua` available:

```sh
texlua tests/test_overlay_v1.0.0.lua
```

Optional Windows launcher checks (without touching an emulator):

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File Launch-Overlay.ps1 -SelfTest
```

The v1.0.0 Lua regression suite passed. The launcher was tested in the development user's Windows Fightcade installation during the 0.5.x series. Full compatibility with every FBNeo version, Windows configuration and ST ROM variant has not been established.

## Support

Report bugs or suggest features through [GitHub Issues](https://github.com/evoralph/Fightcade-Input-Overlay/issues). Include your overlay version, emulator version, game/ROM, viewing mode, and relevant Lua error text. Remove any personal paths, private URLs or session tokens before posting.

Additional game support and compatibility improvements are welcome as future contributions, although no release dates are promised.

## Related project

[**Fightcade Turbo Detector**](https://github.com/evoralph/Fightcade-Turbo-Detector) — a separate replay input-analysis utility by EVORALPH.

## Disclaimer

Independent community utility, not affiliated with or endorsed by Fightcade, FinalBurn Neo or Capcom. Game names and trademarks belong to their respective owners. No game ROMs or game artwork are distributed with this project. This tool is designed for viewing replays and spectating; it is not a cheat detector and should not be used as proof of cheating.

## License

Released under the [MIT License](LICENSE). You may use, modify and redistribute the project as permitted by the license; preserve the copyright and license notices.

---

<div align="center">
  <strong>VIBECODED BY <a href="https://github.com/evoralph">EVORALPH</a></strong><br>
  Built for the Fightcade community.
</div>
