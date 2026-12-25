<img src="Logo.svg" width="88" alt="">

# Raymarch: Cursor

Six click-through cursor effects for macOS 14 and later. Use the menu bar app on its own or control it from [Raymarch](https://github.com/SylvanFranklin/raymarch). Your clicks and drags still reach the app underneath.

![Tentacle, Octopus, Flock, Coral Snake, Whip and Candy Cane following the pointer](Gallery.png)

## Install

Homebrew builds the app from tagged source on your Mac. Install the Xcode command line tools first. The prebuilt ZIP is signed locally and has no Apple notarization ticket, so macOS may block that download.

```sh
brew tap sylvanfranklin/raymarch
brew trust sylvanfranklin/raymarch
brew install sylvanfranklin/raymarch/raymarch-cursor-fx
raymarch-cursor-fx
```

The last command opens **Raymarch: Cursor** in the menu bar. The first launch starts with Coral Snake. Select **None** to remove the overlay, or quit from the menu bar. Each Mac remembers its selection and idle setting. Reopening the app toggles visibility. It never adds a login item.

Upgrading from Tentacle? Quit the old app first. Raymarch: Cursor imports your last style, visibility and idle setting on first launch.

## Control it from Raymarch

Raymarch: Cursor is an optional companion. In `raymarch:extensions`, turn on **cursor**, then run **cursor:effects**. Type to filter, press Return to choose, or press **⌘H** on a row to record a global shortcut. A checkmark follows the current selection, including None.

An effect shortcut toggles that effect. Press ⌥⇧W once for Whip and again to turn it off. Pressing ⌥⇧O while Whip is on switches directly to Octopus. Choosing the current effect in the menu keeps it on. **None** always turns effects off.

To use these shortcuts, add the entries to the corresponding tables in `~/.config/raymarch/config.toml`.

```toml
[extensions.cursor]
enabled = true

[hotkeys.commands]
"cursor:effects" = "shift+cmd+c"
"cursor:effects/Octopus" = "alt+shift+o"
"cursor:effects/Whip" = "alt+shift+w"
"cursor:effects/None" = "alt+shift+n"
```

The URL scheme also works from the shell. Replace spaces in an effect name with hyphens. These commands start the app in the background if needed.

```sh
open -g 'raymarch-cursor-fx://effects/Octopus'
open -g 'raymarch-cursor-fx://effects/Whip?toggle=1'
open -g 'raymarch-cursor-fx://effects/Candy-Cane'
open -g 'raymarch-cursor-fx://effects/None'
```

## Effects

- **Tentacle** and **Coral Snake** glide around the display edge. Click either mouse button to make the tip or snout strike and recoil.
- **Octopus** peeks over the screen edge. Up to eight arms explore independently. The closest two uncurl toward a click.
- **Flock** sends cream and blue birds circling the pointer. They bank, roll and fly away at different speeds.
- **Whip** snaps when you tap either mouse button. Hold for a second to charge the lash, then release to strike where the pointer lands. The gold highlight shows the charge.
- **Candy Cane** follows from below. Click to swing the hook and scatter gold stars.

**Hide After 10 Seconds of Inactivity** starts on. Moving the pointer brings the effect back. Whip leaves its handle visible while idle. **Hide** and **None** hide the entire effect.

### Whip in Herdr

With [Herdr](https://github.com/herdrdev/herdr-app) in front, each crack sends a burst of scanlines across the focused pane. For a stronger effect, select Whip in the menu bar and check **Distort Herdr Text and Graphics**. Letters, borders and progress bars slide apart in strips, split into red, green and blue, then snap back into place. Hold either mouse button for a second before releasing for a wider tear. The effect never edits terminal data or sends keystrokes.

**Glitch Active Herdr Pane** starts on. By itself it uses only window status and layout information. Uncheck it to keep just the whip and sound.

**Distort Herdr Text and Graphics** starts off. When enabled, Raymarch: Cursor asks Herdr to export one image of its own window during the windup. The temporary PNG includes the other visible panes. Raymarch: Cursor reads it in a private local folder, removes the file before decoding, and keeps only the focused pane for the animation. It never uploads the image. Changing tabs or resizing a split discards a mismatched frame. If the image arrives too late, the scanlines still work.

Tested with Herdr desktop 0.1.21 and the default local herdr-core instance. If a dialog is open or the focused pane can’t be located, the whip cracks as usual.

## Build and test

Install the Xcode command line tools, then run `make run`. The app builds locally with Swift and the macOS frameworks.

```sh
make test
.build/check .build/octopus.png --octopus
.build/check .build/whip.png --whip
```

`make test` checks motion, click timing, edge transitions, effect URLs, pane geometry and glitch clipping, then renders the gallery. The renderer also accepts `--flock`, `--candy`, `--tentacle` and `--gallery`. Omit the flag for Coral Snake.

To check the live integration, run `.build/check --live-herdr` in a focused local Herdr pane. This verifies timing, cleanup, cancellation and the menu preference with a silent, invisible test window. Run the same command from another terminal with Herdr visible behind it to check that the glitch stays off. For an end-to-end test including a temporary image of the current Herdr window, run `make test-herdr` from a focused local pane.

`make artwork` regenerates the icon from `Logo.svg` with librsvg (`brew install librsvg`) and the gallery from the Swift drawings. The swish and crack in `Resources/Whip.wav` are timed for contact 150 ms into the clip. `make package` builds a universal Apple silicon and Intel app, checks its signature and bundled assets, and writes a release ZIP under `.build/`. It prints the ZIP’s SHA-256 digest. The [Homebrew formula](https://github.com/SylvanFranklin/homebrew-raymarch/blob/main/Formula/raymarch-cursor-fx.rb) uses the source archive’s digest.
