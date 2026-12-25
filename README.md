# Tentacle

Click-through cursor effects for macOS 14 or later. Run `./build.sh` with the Xcode command line tools installed, then `open Tentacle.app`. Use the menu bar to select an effect, hide, show, or quit. Coral Snake is the initial style. Each Mac remembers your choice. Launching the app leaves login items unchanged.

**Hide After 10 Seconds of Inactivity** is on by default. Each Mac remembers its own setting. After ten seconds of inactivity the effect retreats, leaving Whip's handle visible if Whip is selected. Moving the pointer brings the effect back. Tentacle, Octopus, Coral Snake, Whip's lash, and Candy Cane take 0.95 seconds to retreat and 1.65 seconds to enter on launch or after a full retreat. Birds fly at their own speeds. Manual Hide keeps the entire effect offscreen until you show it again.

Search **cursor:effects** in Raymarch, then filter or select Tentacle, Octopus, Flock, Coral Snake, Whip, Candy Cane, or None. A checkmark marks the current selection, including None when the overlay is disabled. Reopening the app directly toggles visibility.

On both Macs, Raymarch's personal build reads the `choices` list in `~/.config/raymarch/commands/tentacle.lua`. The setting `choice_preference = "local.sylvan.Tentacle:SelectedEffect"` keeps the checkmark in sync with the menu bar. To select an effect from the shell, replace spaces in its name with hyphens. Each command starts Tentacle if needed.

```sh
open -g -a "$HOME/tentacle/Tentacle.app" sylvan-tentacle://effects/Whip
open -g -a "$HOME/tentacle/Tentacle.app" sylvan-tentacle://effects/Candy-Cane
```

Flock sends cream and blue birds circling the pointer. They tuck their wings for a roll on descending turns and weave away from the flock as they leave the screen. Each bird waits 0.16 to 0.33 seconds before chasing a pointer move.

Octopus bobs above the screen edge. Between one and eight arms emerge nearby. Up to two arms hover a short distance from the pointer while the others explore farther away. A left or right click wakes Octopus and makes the nearby arms draw back, uncurl to touch the click location, then recoil. The click still reaches the app underneath.

Candy Cane rises from the bottom of the display. Its base follows the pointer horizontally, even when the pointer moves into a top corner. Left or right click to swing the chunky peppermint hook and send a few gold stars flying. The effect is silent.

Whip keeps its black braided handle near the lower left of the active display, entirely within the bottom third. Tap either mouse button for a quick snap. Hold to draw the lash into a loop. A gold highlight reaches the tip at full power after one second. Release to strike the pointer's location. At full power the louder crack carries the lash across 80% of the display's width, or 80% of its height in portrait. The click or drag still reaches the app underneath.

The bundled swish and crack play together. To replace the sound, put the sharpest part of the crack 150 ms into `Resources/Whip.wav` and rebuild. Without that file, the app uses the closing snap of the macOS screen capture sound.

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
