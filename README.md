<img src="Logo.svg" width="88" alt="">

# Raymarch: Cursor

Seven click-through cursor effects for macOS 14 and later. Use the menu bar app on its own or control it from [Raymarch](https://github.com/SylvanFranklin/raymarch). Your clicks and drags still reach the app underneath.

![Tentacle, Octopus, Flock, Coral Snake, Whip, Candy Cane and Tracers following the pointer](Gallery.png)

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
- **Tracers** connects a cyan halo around the pointer to five numbered points on the active display. Click either mouse button to shuffle them. The points are random and require no screen capture.

**Hide After 10 Seconds of Inactivity** starts on. Moving the pointer brings the effect back. Whip leaves its handle visible while idle. **Hide** and **None** hide the entire effect.

### Whip in Herdr

With [Herdr](https://github.com/herdrdev/herdr-app) in front, each crack sends a burst of scanlines across the focused pane. For a stronger effect, select Whip in the menu bar and check **Distort Herdr Text and Graphics**. Letters, borders and progress bars slide apart in strips, split into red, green and blue, then snap back into place. Hold either mouse button for a second before releasing for a wider tear. The effect never edits terminal data or sends keystrokes.

**Glitch Active Herdr Pane** starts on. By itself it uses only window status and layout information. Uncheck it to keep just the whip and sound.

**Distort Herdr Text and Graphics** starts off. When enabled, Raymarch: Cursor asks Herdr to export one image of its own window during the windup. The temporary PNG includes the other visible panes. Raymarch: Cursor reads it in a private local folder, removes the file before decoding, and keeps only the focused pane for the animation. It never uploads the image. Changing tabs or resizing a split discards a mismatched frame. If the image arrives too late, the scanlines still work.

Tested with Herdr desktop 0.1.21 and the default local herdr-core instance. If a dialog is open or the focused pane can’t be located, the whip cracks as usual.

## Build and test

The app targets macOS 14 on Apple silicon and Intel. Building the core from source uses the Xcode command line tools and [Blood](https://github.com/anomalyco/blood) on Apple silicon. The compiler used here is Blood 0.0.22, whose Mac host requires macOS 15 or later. Put `blood` on your path or set `BLOOD` to its executable path.

```sh
make build
make test
blood check
blood lint
.build/check .build/octopus.png --octopus
.build/check .build/whip.png --whip
```

`make` and `./build.sh` build the core, generate its C header, link Swift against the matching library and sign the app. The app carries the library in `Contents/Frameworks` and runs without a Blood installation. `make run` also opens the app.

`make test` runs Blood tests, a C client, a standalone Swift flock host and the Swift integration suite. It checks motion, click timing, edge transitions, effect URLs, pane geometry and glitch clipping. It writes `.build/gallery.png` and offscreen frame sequences in `.build/scenes/`. All pane images in this suite are synthetic. The renderer also accepts `--flock`, `--candy`, `--tentacle` and `--gallery`. Omit the flag for Coral Snake.

`make compare` runs identical inputs through the original Swift engine at `9338528` and the current Blood engine. It checks motion, flight and shape values over six simulated displays at 30–240 Hz with an absolute tolerance of `1e-8`. It also compares the gallery, six individual images, 150 display frames and 40 pane frames byte for byte. Both sets remain in `.build/compare/` for inspection. This optional test needs the original commit in the local Git history.

To check the live integration, run `.build/check --live-herdr` in a focused local Herdr pane. This verifies timing, cleanup, cancellation and the menu preference with a silent, invisible test window. Run the same command from another terminal with Herdr visible behind it to check that the glitch stays off. The separate `make test-herdr` target requests a temporary image of the current Herdr window.

`make artwork` regenerates the icon from `Logo.svg` with librsvg (`brew install librsvg`) and the gallery from the native painters. Whip schedules the 150 ms transient in `Resources/Whip.wav` to land at 180 ms after release.

## Reuse the Blood core

[Core](Core/) owns the display motion, button and idle state, procedural geometry, bird flight and scanline pattern. Swift owns AppKit, CoreGraphics painting, preferences, URL handling, audio playback and Herdr access. No screen pixels or pane contents enter Blood.

`make core` writes `CursorFX.h` and `libCursorFX.dylib` under `.build/blood/$(uname -m)/`. The [core guide](Core/README.typ) covers the Blood and C entry points, ownership and frame sampling. The [standalone flock example](Tests/FlockHost/main.swift) drives a smaller, continuously orbiting formation from a fixed focus. A Swift host can use just `Sources/Blood.swift` and `Sources/Flock.swift` with the header and library.

## Universal builds

`make package` builds and tests from source and checks both architectures in the executable and library. It unpacks the ZIP, verifies the signed app and bundled assets, then reruns the offscreen tests against the embedded library with Swift optimizations enabled. It prints the SHA-256 digest of the verified ZIP in `.build/`. The [Homebrew formula](https://github.com/SylvanFranklin/homebrew-raymarch/blob/main/Formula/raymarch-cursor-fx.rb) uses the source archive’s digest.

For a build host without a native Blood compiler, run `UNIVERSAL=1 make core` on a supported Mac. Copy the matching `.build/blood/universal/` directory to the build host and use the same Cursor FX revision. The Swift build accepts that directory directly.

```sh
CURSOR_FX_CORE=/path/to/universal ./build.sh
```
