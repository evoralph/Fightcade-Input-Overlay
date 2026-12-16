FIGHTCADE INPUT OVERLAY v1.0.0
=============================
First public release - December 15, 2026
Unofficial community tool for Super Street Fighter II Turbo (ST).

Watch both players' joystick movements and six attack buttons in real time
when watching a Fightcade ST replay or spectating a live match.

QUICK START (WINDOWS)
---------------------
1. Extract ALL files from the ZIP into a folder you can keep, such as
   Documents\Fightcade Input Overlay. Do not run from inside the ZIP.
2. In Fightcade, start an ST replay or spectate a live ST match.
3. Double-click Launch-Overlay.cmd. The overlay should appear in the game.
4. Double-click Launch-Overlay.cmd again to stop it. Or press Alt+6 in the
   game window to cycle opacity through OFF and back to 100%.

The Lua window opens briefly and minimizes automatically upon successful
loading. Start the launcher again when you open a new replay or spectator
session. It is not a background service and does not auto-load in new games.

No extra software, installation into Fightcade, or administrator rights are
required. The three runtime files must remain in the same folder:
  Launch-Overlay.cmd
  Launch-Overlay.ps1
  Input-Overlay.lua

OPTIONAL DESKTOP SHORTCUT
-------------------------
Right-click Launch-Overlay.cmd > Show more options > Send to >
Desktop (create shortcut). Rename the shortcut Fightcade Input Overlay.
Do not move the CMD file by itself; it needs the other runtime files.

KEYBOARD SHORTCUTS
------------------
Use these in the Fightcade game window while the overlay script is loaded.

 Alt+1   Cycle themes: Classic Arcade, Midnight Neon, Competition, Original
 Alt+2   Move overlay up
 Alt+3   Move overlay down
 Alt+4   Move overlay left
 Alt+5   Move overlay right
 Alt+6   Cycle opacity: 100%, 80%, 60%, 40%, 20%, OFF, then back to 100%
 Alt+L   Open Fightcade's built-in Lua Script window (native shortcut)

Position adjustments move BOTH player panels one native pixel per press
by default. The bottom edge and left/right limits prevent the panels from
moving outside the game screen.

Your preferences are saved automatically. OFF temporarily clears the
overlay without stopping the script, so Alt+6 can bring it back. When
starting a new session, the last nonzero opacity is restored.

FEATURES
--------
- Two arcade-style joysticks; six labeled attack buttons per player.
- Buttons illuminate when pressed, with a short four-frame release glow.
- Compact 242x38-pixel default layout on the 384x224 ST game screen,
  including a center gap for Fightcade's spectator count. No player headers.
- Staggered punch/kick rows and centered labels.
- Four themes, live position adjustments and six opacity states.
- Preferences saved across sessions.
- Standalone script: does not load Training Mode or its hitboxes.

COMPATIBILITY AND SAFE OPERATION
--------------------------------
Designed for Windows Fightcade 2 / FBNeo and Super Street Fighter II Turbo
(including the Japanese Super Street Fighter II X version, ssf2xjr1).
The script also recognizes several other ST ROM variants, but they have not
all been tested in the actual client. Other games are not supported.
Windowed mode is recommended for launcher compatibility.

The launcher targets only replay and spectator processes. The Lua script
also checks the ROM and FBNeo's current replay/spectator status before
reading inputs. If viewing mode cannot be confirmed, it refuses to draw or
read inputs. It does not write game memory, alter game inputs, inject DLLs,
modify the emulator, or transmit player/replay information. It only reads
the emulator's reported inputs and draws a local visualization.

Fightcade allows one Lua script at a time. If a different script is selected,
the launcher asks before replacing it. This can stop an active Training Mode
session, but it does not change the Training Mode files or remove its menu.
A normal fresh, empty Lua window does not require confirmation.

SETTINGS (OPTIONAL)
------------------
Saved preferences are located at:
  %LOCALAPPDATA%\Fightcade_Input_Overlay.settings.ini

Open this path with Notepad after stopping the overlay if you want finer
adjustments than the hotkeys provide. To reset defaults, stop the script
and delete only this settings file and its .bak backup (if present).
Then launch the overlay again.

Common settings:
  skin=classic                classic / midnight / competition / original
  overlayOpacity=100          visible opacity percentage (20-100)
  showButtonLabels=true       true / false
  afterglowFrames=4           release glow in frames (0-12)
  panelOpacity=220            background alpha (0-255)
  panelGap=30                 space between player panels
  offsetX=0                   horizontal offset from center
  bottomClearance=0           distance from the bottom of the game
  nudgeStep=1                 pixels per position shortcut

TROUBLESHOOTING
---------------
Overlay does not appear:
  - Confirm that an ST replay or live spectator session is running, and
    resume playback if paused.
  - Use windowed mode; run both programs at normal (not admin) permissions.
  - Press Alt+L manually if the Lua window did not open, then retry.
  - If it is still not working, use the manual method below and check the
    Output Console for [Input Overlay 1.0.0] VIEWING or BLOCKED messages.
  - Send the Lua output/error text when asking for assistance. Do not share
    full process command lines or private replay URLs.
  - Use a short folder path with ordinary Windows-compatible characters
    if the launcher reports an unsupported or too-long script file path.

If Windows blocks the downloaded script:
  Review the source files first. If you trust the ZIP, right-click the
  downloaded ZIP > Properties > Unblock (if present), apply and re-extract.
  The CMD uses Windows PowerShell with RemoteSigned for that process only.
  If a machine policy prevents it from running, use manual loading instead;
  do not disable security features or change system-wide execution policies.

MANUAL LOADING (NO LAUNCHER REQUIRED)
------------------------------------
1. While viewing an ST replay or spectator match, press Alt+L, or choose
   Game > Lua Scripting > New Lua Script Window.
2. Click Browse and select Input-Overlay.lua from the extracted folder.
3. Click Run.
4. Minimize the Lua window; closing it or clicking Stop stops the overlay.

UPGRADING FROM AN EARLIER VERSION
---------------------------------
Stop the old overlay (or close the old emulator session) first. Extract
the new release to its own folder or replace all three runtime files
together. Your saved settings are retained. Update any desktop shortcut
that points to an old folder.

If you previously tried our experimental Training Mode replacement or
add-on, restore your preserved original Training Mode script and addon
configuration before using this standalone package. Do not overwrite an
existing backup. New users do not need to touch any Fightcade files.

UNINSTALL
---------
Stop the overlay or close the game, then delete the extracted folder and
any desktop shortcut you created. Optionally delete the settings INI
and its .bak file above. The Fightcade installation is left unchanged.

RELEASE INFORMATION
-------------------
v1.0.0 promotes the confirmed v0.5.6 implementation without changing
the rendering, input mapping, viewer checks, launcher logic or shortcuts.
The overlay and launcher source are included; no compiled binaries are
distributed. The optional test_overlay_v1.0.0.lua is for developers, not
required to use the overlay.

Testing: ST replay and live spectating were confirmed on the development
user's Fightcade installation; launcher loading and the opacity OFF fix
were also confirmed there. Automated Lua regression tests cover controller
mapping, themes, placement, settings, viewing guards, and all opacity
states. Other Windows installations, FBNeo builds and all recognized ROM
variants have not been comprehensively tested. In particular, the launcher
uses native Windows controls and may need adaptation if Fightcade changes
its interface. No assurance of universal compatibility is implied.

Developer checks (optional):
  texlua test_overlay_v1.0.0.lua
  powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File Launch-Overlay.ps1 -SelfTest
Run these from the extracted folder. The latter requires Windows and
does not interact with a running emulator.

License: MIT. See the included LICENSE file.

This is an independent community utility, not an official Fightcade or
Capcom release.
