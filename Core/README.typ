#set page(paper: "us-letter", margin: (x: 0.83in, y: 0.76in),
  footer: context [
    #set text(size: 9pt, fill: rgb("65656c"))
    Raymarch Cursor FX #h(1fr) Blood core    /    #counter(page).display()
  ])
#set text(size: 10.5pt)
#set par(leading: 0.65em)
#show heading: set text(fill: rgb("842b2c"))
#show raw.where(block: true): it => block(
  width: 100%, inset: 9pt, fill: rgb("f7f5f3"), radius: 3pt, it,
)

= Cursor FX in Blood

The package is `cfx`. Its public API uses display-local points, a bottom-left origin, radians and monotonic seconds. Keep one `Scene` per display. Pass an empty `Target {}` when the pointer is elsewhere. A point at the origin is a valid target.

To use a sibling checkout, add `Dep { name: "cfx", source: .Path { path: "../cursor-fx" } }` to the host package's `deps` list. Point the path at the directory containing `package.blood`.

== From input to a frame

```blood
let size = cfx.Size { width: 1440.0, height: 900.0 }
let scene = cfx.Scene.new(.Octopus, size)
let mesh = cfx.Mesh.new()
let focus = cfx.Target.at(cfx.point(900.0, 300.0))
scene.mouse(0, true, focus, 1.0)
let events = scene.advance(1.01, focus)
if events.redraw && scene.visible {
    let frame = scene.pose.layout().sample(mut mesh)
    assert frame.octopus.followers > 0
}
```

Send each button transition to the display scenes, including a missing local target for a drag across displays. Advance exactly once per tick. The core caps the integration step at 50 ms and uses elapsed time for idle and strike timing. A Whip crack is a one-shot event. The host schedules sound and Herdr work from the hit timestamp.

On redraw, invalidate the previous regions, sample if visible, then invalidate the new regions. Reuse the mesh and keep the previous drawing when no redraw is requested. This leaves the idle Whip grip in place. Flock uses the separate flight API on the next page.

== The C boundary

`make core` produces a matched `CursorFX.h` and `libCursorFX.dylib`. Import the generated header directly. The same definitions in `bridge.blood` produce both architectures. The Swift shell embeds the library using `@rpath` and signs it before signing the app.

+ Call `cfx_v1_defaults` and copy its `scene`. Set `pose.style` and `pose.motion.size`. The defaults also carry contact, duration and idle constants.
+ Use `cfx_v1_mouse` for input and `cfx_v1_advance` for time. Pass the resulting pose to `cfx_v1_layout`. The layout can also describe a still in local arm or cane coordinates.
+ Zero-initialize every output record and array before first use. Blood validates enum tags on entry, including in spare capacity. Use `calloc` or zero the newly added slots after `realloc`.
+ Call `cfx_v1_sample` with a frame and four caller-owned arrays. Empty slices may use `(NULL, 0)`. On a short buffer the call returns false, reports required element counts in `frame.counts` and leaves all four arrays untouched. Grow and retry the same layout. Read only the reported prefixes.
+ Keep mutable arguments disjoint. Check `cfx_rt_last_trap_code()` immediately after each call on the calling thread. A nonzero code invalidates the result. Discard that state and reinitialize before continuing. No pointers are retained.

Spans use element offsets. A limb's `spine` indexes sections. Each patch's `vertices` indexes points in drawing order. The painter chooses colors and stroke widths. For the Whip glitch, pass pane dimensions, impact location, time, power and image availability to `cfx_v1_glitch_sample`. The host alone reads and draws pixels.

#pagebreak()
= Flock as a component

A flight session has its own bird slots and delayed target history. It can follow a transcription indicator, a cursor or a recorded point. Use the host's frame clock even when the focus stays still. Call `flock.clone()` to take an independent snapshot.

```blood
let flock = cfx.Flock {}
let config = cfx.FlockConfig {
    count: 4, cycle: 0.0
    orbit_scale: 0.4, bird_scale: 0.6
    delay: 0.0, delay_step: 0.0
}
let size = cfx.Size { width: 420.0, height: 260.0 }
let focus = cfx.Target.at(cfx.point(210.0, 130.0))
for i in 0..120 {
    flock.update(config, focus, size, i.to_f64() / 60.0, 1.0 / 60.0)
}
flock.for_each { bird =>
    let pose = bird.pose()
    assert pose.bounds.intersects(size)
}
```

The cursor uses seven birds. A session supports up to sixteen. Each step updates the active slots in place. Use `for_each` to visit them in stable order. Use the center, velocity, bank, scale and beat directly for custom artwork, or `bird.pose()` for projected wings, feather curves, depth ordering and redraw bounds.

#table(
  columns: (39%, 61%), inset: 5pt,
  stroke: (x, y) => (bottom: 0.45pt + rgb("d0ccca")),
  [*Formation controls*], [*Effect*],
  [`cycle`, `duration`, `stagger`], [A nonpositive cycle keeps the formation present. An absent focus always initiates departures.],
  [`delay`, `delay_step`, `inset`], [Set pursuit delay per slot and the focus margin. History retains up to 256 samples. Each margin is capped at half the canvas dimension.],
  [`arrival_margin`], [Start each bird this many points beyond the canvas.],
  [`orbit_scale`, `aspect`, `orbit_rate`], [Change the size, shape and angular speed of the orbit.],
  [`pursuit`, `cruise`, `cruise_step`], [Set the approach gain and speed limits in points per second.],
  [`bird_scale`, `beat_rate`], [Scale the birds independently of the orbit. Set the beat rate to zero to freeze wingbeats during flight.],
)

== Calling from another Mac app

Zero-initialize a `cfx_Flock` and use the flock configuration from `cfx_v1_defaults`. Call `cfx_v1_flock_update` with a nonnegative step. The cursor uses `events.flock_target` and `events.dt`. Keep advancing after focus disappears until the last bird exits.

`cfx_v1_flock_sample` returns the active count, writing at most the supplied capacity. Retry sampling after growth if necessary. A Swift host can compile just `Sources/Blood.swift` and `Sources/Flock.swift`. See `Tests/FlockHost/main.swift` and `Tests/Bridge.c` for working clients.
