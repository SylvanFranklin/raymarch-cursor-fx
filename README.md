# Tentacle

A click-through cartoon octopus arm for macOS 14 or later. Run `./build.sh` with the Xcode command line tools installed, then `open Tentacle.app`. Use 🐙 in the menu bar to hide, show, or quit. Launching the app leaves login items unchanged.

The arm follows the pointer on each display. A 10-point margin near equal distances prevents rapid edge switching. The loop leaves space for the pointer and opens during quick movements. The overlay requests the screen saver window level across Spaces. macOS controls protected system surfaces.

To test edge transitions and render sample poses with a dot marking the cursor, run

```sh
swiftc Sources/Arm.swift Sources/Motion.swift Tests/main.swift -o /tmp/tentacle-check
/tmp/tentacle-check /tmp/arms.png
```
