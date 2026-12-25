# Tentacle

Click-through cursor effects for macOS 14 or later. Run `./build.sh` with the Xcode command line tools installed, then `open Tentacle.app`. Use the menu bar to select an effect, hide, show, or quit. Coral Snake is the initial style. Each Mac remembers your choice. Launching the app leaves login items unchanged.

**Hide After 10 Seconds of Inactivity** is on by default for all effects. After ten seconds without pointer movement the overlay retreats. Arms and snakes slide offscreen over 0.95 seconds. Birds fly out at their own speeds. Moving the pointer brings back the selected effect. It stays selected until you change it. For arms and snakes, the entrance takes 1.65 seconds on launch and after a full retreat. Each Mac remembers its own setting. Manual Hide keeps the arm offscreen until you show it again.

Search **cursor:effects** in Raymarch, then filter or select Tentacle, Octopus, Flock, Coral Snake, Whip, Candy Cane, or None. A checkmark marks the current selection, including None when the overlay is disabled. Reopening the app directly toggles visibility.

Raymarch's personal build supports a native search submenu via the script setting `choices`. Both configurations use `choice_preference = "local.sylvan.Tentacle:SelectedEffect"` to follow the menu bar selection. The Lua command in `~/.config/raymarch/commands/tentacle.lua` and the Mini's shell script use the selected label with spaces replaced by hyphens. For example, `open -g -a "$HOME/tentacle/Tentacle.app" sylvan-tentacle://effects/Coral-Snake` sets the effect, starting the app if needed.

Flock sends cream and blue birds circling the pointer. They tuck their wings for a roll on descending turns and weave away from the flock as they leave the screen. Each bird waits 0.16 to 0.33 seconds before chasing a pointer move.

Octopus bobs above the screen edge. Between one and eight arms emerge nearby. Up to two arms hover a short distance from the pointer while the others explore farther away. A left or right click wakes Octopus and makes the nearby arms draw back, uncurl to touch the click location, then recoil. The click still reaches the app underneath.

Candy Cane swings a striped peppermint hook toward each left or right click and springs back silently.

Whip has a braided leather handle and a tapered lash. A left or right click sends a loop toward the tip, with a crack timed to contact before the lash recoils. The click still reaches the app underneath. By default the snap comes from the closing part of the macOS screen capture sound. To bundle a custom recording, place it at `Resources/Whip.wav` with its transient 25 ms from the start and rebuild.

Tentacle and Coral Snake rest a short distance from the pointer. Left or right click to make the tip or snout strike the click location and recoil.

The arm follows the pointer on each display. The tip moves first and the body bends behind it. After about 0.45 seconds the base starts gliding around the outside of the screen. Short moves settle sooner, while a trip halfway around the display takes about 15 seconds. Changing direction mid-glide steers the base without restarting the delay. A 10-point margin near equal distances prevents rapid edge switching. The loop leaves space for the pointer and opens during quick movements. The overlay requests the screen saver window level across Spaces. macOS controls protected system surfaces.

To test edge transitions and render sample poses with a dot marking the cursor, run

```sh
swiftc Sources/Arm.swift Sources/Motion.swift Sources/Octopus.swift Sources/Flock.swift Sources/Whip.swift Sources/CandyCane.swift Tests/main.swift -o /tmp/tentacle-check
/tmp/tentacle-check /tmp/gallery.png --gallery
/tmp/tentacle-check /tmp/snake.png
/tmp/tentacle-check /tmp/arms.png --tentacle
/tmp/tentacle-check /tmp/octopus.png --octopus
/tmp/tentacle-check /tmp/flock.png --flock
/tmp/tentacle-check /tmp/whip.png --whip
/tmp/tentacle-check /tmp/candy.png --candy
```
