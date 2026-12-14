# Tentacle

A click-through snake or octopus arm for macOS 14 or later. Run `./build.sh` with the Xcode command line tools installed, then `open Tentacle.app`. Use 🐍 or 🐙 in the menu bar to choose Snake or Tentacle, hide, show, or quit. Snake is the initial style. Each Mac remembers your choice. Launching the app leaves login items unchanged.

**Hide After 10 Seconds of Inactivity** is on by default for both styles. After ten seconds without pointer movement the overlay slides offscreen over 0.95 seconds. Moving the pointer brings it back. The entrance takes 1.65 seconds on launch and after a full retreat. Each Mac remembers its own setting. Manual Hide keeps the arm offscreen until you show it again.

Reopening the app toggles visibility for the selected style. The Raymarch command **cursor:tentacle_toggle** uses this behavior through `~/.config/raymarch/commands/tentacle.lua`. It expects the bundle at `~/tentacle/Tentacle.app` and starts it if needed.

The arm follows the pointer on each display. The tip moves first and the body bends behind it. After about 0.45 seconds the base starts gliding around the outside of the screen. Short moves settle sooner, while a trip halfway around the display takes about 15 seconds. Changing direction mid-glide steers the base without restarting the delay. A 10-point margin near equal distances prevents rapid edge switching. The loop leaves space for the pointer and opens during quick movements. The overlay requests the screen saver window level across Spaces. macOS controls protected system surfaces.

To test edge transitions and render sample poses with a dot marking the cursor, run

```sh
swiftc Sources/Arm.swift Sources/Motion.swift Tests/main.swift -o /tmp/tentacle-check
/tmp/tentacle-check /tmp/snake.png
/tmp/tentacle-check /tmp/arms.png --tentacle
```
