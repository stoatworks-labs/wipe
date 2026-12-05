# wipe

A vision mixer's analogue pattern generator as an FFGL **mixer** for Resolume
Arena/Avenue, and as an OpenFX **transition** for Resolve/Vegas/Nuke/Natron
(`source/ofx/WipeOFX.cpp`). C++/GLSL, CMake MODULE → universal `.bundle`
(macOS) + Windows `.dll`, and `Wipe.ofx.bundle` for macOS/Windows/Linux. MIT.
Public; released at v0.1.0 (2026-09-23), and v0.2.0 adds the OpenFX build.
**v0.2.1 is next**: Opacity moves to index 0, which Arena hides, so Aspect Comp
can be reached, and the host fixes in Notes (integrated Mod Speed, the clock
rebase, the Area cache, `HostGLState`, a quiet constructor). No Arena presets.
On Windows v0.1.0 was probed by hand in Arena (see "Not done yet"), after
genlock, the first mixer, was measured there. v0.2.1 in Arena 7.29 on macOS:
over REST, listed as a blend mode, 25 controls from Law, Opacity (index 0)
hidden, Aspect Comp listed and reachable, Pattern and Aspect Comp read back what
was set; logging builds saw the layer's fader and a transition reach Opacity by
name; the picture never watched (REST can't serve a mixer's). v0.2.1 on
Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.

Read `AGENTS.md` before changing the waveforms, the level laws, or any
tolerance in the harness. Read `~/dev/genlock/AGENTS.md` (the fleet's account
of how an FFGL mixer behaves; the released copy with the Arena measurements is
`~/Projects/resolume/genlock/AGENTS.md`) before touching `ProcessOpenGL`.

## Commands (CMake)
- Configure: `cmake -B build -DCMAKE_BUILD_TYPE=Release`
- Fast dev build: add `-DCMAKE_OSX_ARCHITECTURES=arm64`
- Build: `cmake --build build`
- The OpenFX plugin builds alongside: `build/Wipe.ofx.bundle` (`-DBUILD_OFX=OFF`
  to skip it). `-DWIPE_BUILD_FFGL=OFF` configures the OFX plugin alone with
  nothing but a compiler — no FFGL SDK, no GLEW (the Linux job).
- Install into Arena: `cmake --install build` → `~/Documents/Resolume Arena/Extra Effects`
  (yes, Extra Effects, although this is a mixer: Arena has one FFGL folder and
  no `Extra Mixers` — measured on genlock. See AGENTS.md.)
- Render a frame offline: `./build/wptest --out /tmp/f.png --size 1920x1080`
- Choose the two inputs: `--input-a video --input-b graphic`
  (a is **A**, the layer below; b is **B**, this layer, wiped in. Also
  `quads-a`, `quads-b`, `black`, `white`, `flat`.)
- Set anything by name: `--set "Pattern=4" --set "Opacity=0.3" --set "Softness=0.25"`
  (options by index: Pattern 0..6 = Horizontal, Vertical, Box, Diamond, Circle,
  Clock, Matrix; Law 0 Edge, 1 Area)
- Drive the fader to alternate ends first: `--transitions N` (for Flip-Flop)
- List parameters: `./build/wptest --list`
- Film through it (the fleet's `--pipe` format, with a second input):
  `ffmpeg … -f rawvideo -pix_fmt rgba - | ./build/wptest --pipe --size WxH
  [--pipe-src FILE_OR_FIFO] [--src-size WxH] [--fps N] [--script cues.txt] |
  ffmpeg -f rawvideo -pix_fmt rgba -s WxH -i - out.mov`. stdin is A (the layer
  below), `--pipe-src` is B (this layer; without it `--input-b` is held).
  Cues are `frame Name value`, value in the parameter's host units (0..1;
  the option index; Multiples 1..8), linear between keys; unknown names and
  the About block are refused. The clock is SetTime in **ms**, frame-relative,
  as Arena sends it. A partial frame at EOF ends the run.

## Verify
- Everything: `tools/verify.sh` (fresh universal build, the 16 suites, the
  repeated draws, 13 of the suites again on Apple's software renderer, the
  sweep, registration, lipo, plist, codesign, `oxbow probe`, the OpenFX bundle
  through ofxprobe, the bench)
- No name over 16 characters, none used twice, parameter 0 is **Opacity**
  (standard, default 0.5), and ids 0..20 in the declared order by LITERAL id:
  `./build/wptest --names`
- Two inputs, two sizes, two MaxUVs, and the guards: `./build/wptest --mixer`
- Opacity 0 IS A and 1 IS B, every pattern, bitwise: `./build/wptest --ends`
- The edge where Edge law puts it, circle vs ellipse: `./build/wptest --edge`
- The B area where Area law puts it, every pattern: `./build/wptest --area`
- The edge width follows the waveform's slope: `./build/wptest --softness`
- So does the border's: `./build/wptest --border`
- The wobble is the stated sine and it travels: `./build/wptest --modulation`
- Alternate transitions reverse: `./build/wptest --flipflop`
- The host's habits (v0.2.1; AGENTS.md has what each found on v0.2.0):
  - `--host`: index 0 set BY INDEX, 0 to 1 in tenths, is the wipe at that
    Opacity bitwise (a second instance set by name), A at 0, B at 1, every
    tenth moves it; both laws, both rasters. A layout check for a host that
    drives a mixer's first parameter by index; Arena does not
  - `--clock`: the unit left to the vote, paced in real time, from Arena's
    88,113,550 ms and again in seconds: no step over 0.25 s, `elapsed` stays the
    instance's own time, and on the host's step to 1e-9 once settled
  - `--speed`: Mod Speed nudged 1 → 1.004 Hz ten minutes in moves the phase by
    one frame's worth at the new speed, not 2.4 cycles
  - `--glstate`: a dirty host (every binding taken, unit 3 active, blending,
    scissor and culling on) gets every piece of its state back after InitGL and
    every draw, and the same picture as a clean one (320x180)
  - `--construct`: the process's first constructor under 1 ms and no log
    folder, a plain path and one a shell would quote; the first line logged
    makes it. It spawns `wptest --construct-probe DIR` (internal), so the
    constructor is the process's first
  - `--cache`: the Area law solved once over nine identical frames with the
    stack scribbled right before each ProcessOpenGL; moving the fader solves
    again (320x180)
- `--repeat N` (1-16) draws every instant N times at one SetTime, as Resolume
  does. verify.sh's "repeat" step pipes a 40-frame take (Flip-Flop, Area law,
  the fader crossing both ends, Mod Speed ramping) once and `--repeat 3`, and
  `cmp`s them; the same take at 20 fps must differ
- The OpenFX build's C++ shader IS the GLSL, pixel for pixel: `./build/wptest --cpu`
- The OpenFX build's CPU cost at 1080p, 1 thread and all: `./build/wptest --cpu-bench`
- The OFX bundle in a host: `ofxprobe --dir build` (the fleet's probe, in
  resolume-ofx-bridge, hosts the Transition context since its v0.10.0, so
  `--context transition` renders it). verify.sh uses `../resolume-ofx-bridge/build/ofxprobe`
  (`OFXPROBE=/path/to/probe` names another) and renders the Transition,
  and since that probe also has `--quirks fusion` (no frame rate anywhere: stricter than
  Resolve's Fusion page, which leaves it off the clips but gives the effect's)
  verify.sh renders the General context that way and checks the modulator
  falls back to 24 fps
- ms/frame, 720p through 4K, and the Area law's CPU cost: `./build/wptest --bench`
- No dead controls: `python3 tools/sweep.py` (`--size WxH`, `--jobs N`)
- Any check on Apple's software renderer, as the GPU-less CI runner gets it:
  `WPTEST_RENDERER=software ./build/wptest --area` (verify.sh runs 13 of the 16
  there: all but `--names`, `--clock` and `--construct`, which read no pixels)
- ctest has all 16 suites, and CI runs ctest
- The browser demo's shaders are still the plugin's:
  `python3 demo/tools/check_shaders.py` (verify.sh runs it)

The pixel checks run at 640x360 and 320x180 (`--glstate` and `--cache` at
320x180 only) and carry their own negative control; `--clock` and
`--construct` read no pixels and have none.

## Notes
- **This is an `FF_MIXER`.** The type is the eighth argument of
  `CFFGLPluginInfo`; `SetMinInputs`/`SetMaxInputs` are a **separate**
  declaration. `verify.sh` asserts both through `oxbow probe`.
- **`inputTextures[0]` is A (the layer below), `[1]` is B (this layer).** Each
  has its own `MaxUV` and half-texel inset, applied once in its own fetch. The
  vertex shader passes UV through unscaled.
- **The scoped bindings are declared interleaved** — activate(0), bind(0),
  activate(1), bind(1) — because each clears to 0 on exit rather than restoring.
- **`HostGLState` (`GLState.h`) is declared before every Scoped\***, in
  `ProcessOpenGL` AND `InitGL`, so it is destroyed last and puts the host's
  program, active unit, both units' textures, vertex array and array buffer
  back. `FFGLScreenQuad::Initialise` clears the VAO and `GL_ARRAY_BUFFER`, which
  is why InitGL needs it too. It also switches blending, depth, culling and
  scissor off while the wipe draws (the wipe replaces what is under it) and
  restores them after. `--glstate` dirties all of it first.
- **The waveform is evaluated in `q`**, a rotated, aspect-scaled copy of picture
  space about the positioner (`Waveform.h`). Every pattern is a formula in H
  and V; the CPU derives the frame, the waveform's range over the picture, and
  the pixel-to-waveform factor; the shader evaluates per pixel.
- **The fader is `Opacity`, at index 0, and both the name and the place are
  load-bearing.** Resolume drives a mixer parameter named `Opacity`, wherever
  it sits, from the layer's opacity fader (measured on genlock and on Wipe;
  writes to the mixer's own slider are overridden) and from a transition
  (logging builds, Arena 7.29 on macOS). Arena hides a mixer's index 0, and the
  fader is the one control that may stay hidden, so from v0.2.1 it sits there.
  0 is A, 1 is B. The shader's uniform is still called `Position`.
- **The fader's ends are a branch in the shader**: Opacity ≤ 0 fetches A,
  ≥ 1 fetches B, nothing else runs. That is what makes them bitwise.
- **Softness, Border Width and Mod Amount are pixels on the horizontal ramp.**
  Every other pattern converts through its reference slope
  (`Derived::unitsPerPixel`) and its edge follows its own slope from there.
- **A zero-width border is out of circuit.** Two comparators of different gain
  at one level disagree across the whole soft edge; the shader skips the second
  comparator when `BorderW` is 0.
- **Area law solves on the CPU** by bisection over a closed-form area
  (polygon and disc clipping, a rank permutation for the matrix), cached until
  something changes. The matrix's Feistel permutation exists twice, in C++ and
  GLSL, integer for integer.
- **Never `memcmp` a padded struct for a cache key.** `Frame` has two bytes of
  padding after `aspectComp`, built in ProcessOpenGL's stack slot, so they hold
  whatever the host's calls left: until v0.2.1 the Area cache missed every
  frame the host's stack moved. `sameFrame` compares field by field, with a
  `static_assert` on `sizeof( Frame )`: add a field, compare it there.
  `--cache` scribbles the stack **right before** ProcessOpenGL; scribbled any
  earlier, the harness's own GL calls leave the same bytes and the old cache
  passed on the GPU.
- **The clock is frame-relative and reduced in double** before the shader sees a
  phase. Resolume counts milliseconds and a float stops resolving them at ~5e8.
- **The epoch moves when the clock changes source.** Until the unit vote
  settles the clock runs on the wall from zero; on the frame Arena's clock takes
  over (four or five frames in), `elapsed` carries on by that frame's own step
  on the host's clock. v0.2.0 jumped to Arena's absolute time there (88,113 s
  a minute after launch) and the modulator with it. `--clock`.
- **The FFGL build's modulator phase is integrated** (`timing::Phase`:
  phase += speed × dt per new instant), so turning Mod Speed changes the rate,
  never the phase reached; a repeat draw at the same time adds nothing. The
  OpenFX build keeps `ModPhase( frame time, speed )` so a frame renders alone
  and scrubs. `--speed`.
- **`diag::init` touches no disk** (the constructor calls it): the folder, the
  file and the build line wait for the first line logged, InitGL's or
  SetHostInfo's. Arena 7.29 deletes the SDK's prototype mid-instantiateGL behind
  a slow constructor. `--construct`.
- **Flip-Flop never alternates under a transition.** A transition runs Opacity
  0 → 1, and the jump back to 0 for the next counts as an arrival at the other
  end, so the two flips cancel. Harmless; the guide says so.
- `SetParamInfo` clamps a STANDARD default into 0..1, so every ranged parameter
  is 0..1 and the conversions live in `Controls.cpp`; the two Multiples are
  `FF_TYPE_INTEGER`, which is exempt.
- Override `SetTextParameter` to return `FF_SUCCESS` for the About block, or no
  host can instantiate the plugin at all.
- `wipe_core` is an OBJECT library, not STATIC — the plugin registers itself
  from a file-scope constructor nothing references by name.
- macOS build must be universal. Verify with `lipo`, never the build log.
- **Parameter 0 is the mix value: Opacity.** Arena does not show a mixer's
  first parameter (measured on genlock and on Wipe: 2026-09-23, Arena 7.27.1,
  the panel showed 25 of 26 and the missing one was index 0), and it does not
  drive it: a logging build in Arena 7.29 on macOS saw v0.2.0's Aspect Comp
  there written once at load and never again. Until v0.2.0 index 0 was
  `Aspect Comp`, parked as "harmless if never reached", so nobody could turn
  it off; the wipe itself worked, because Arena drives the control named
  Opacity (then index 4) from the fader and transitions. From v0.2.1 the Fader
  group (Opacity, Law) is ids 0-1 and everything else keeps its order; Arena
  keys saved values by name, so old compositions load the same. Never put
  anything but the mix value at index 0. `--names` pins the order by literal
  id, `--host` sets index 0 by index (a layout check, not Arena's habit), and
  `verify.sh`'s oxbow step asserts `[ 0] Opacity`. The OpenFX build keeps
  Pattern first: no OpenFX host hides a parameter.
- FFGL id is `WP01`. Display name `SW Wipe`.
- **The CPU half of a frame is `Pass.cpp`, shared by both builds.**
  `BeginPass` (the frame, the comparators in W units, the modulator's phase),
  `LevelFor` (Edge law, or the Area solve) and `UniformsFor` (the floats the
  shader gets) were the top of `ProcessOpenGL`; the FFGL build still calls
  them, bit-for-bit as before. `HostValues` holds the defaults both builds
  declare. Only the Flip-Flop, the integrated modulator phase and the Area-law
  cache stay in `Wipe.cpp`.
- **`Shade` in Pass.cpp is the wipe shader mirrored in C++** (`//= mirrored`),
  for the OpenFX CPU render. **Edit both.** `wptest --cpu` fails if they
  drift. The GLSL's own marker is a C++ comment above `kWipeShader`, not
  inside it, because `demo/plugin.js` must match the raw string to the
  character.
- **OpenFX: a Transition.** `com.stoatworks.wipe`, label `Wipe`, group
  `Stoatworks`. SourceFrom = A (shown whole at Transition 0), SourceTo = B,
  `Transition` = Opacity. Also declares the General context (same clips,
  `Transition` an ordinary keyframeable param) for Nuke/Natron/Fusion. No
  Flip-Flop (state across frames); the modulator's phase is
  `time / fps × Mod Speed` (the FFGL build integrates it); its controls keep
  the Pattern group first (FFGL now puts Fader first); the Area law is solved
  every frame; inputs are read
  pixel for pixel; pixel sizes scale with the render scale; Aspect Comp folds
  in the pixel aspect (`Frame::pixelAspect`, 1 in FFGL). See AGENTS.md.
- `demo/` is the browser demo at wipe-demo.stoatworks-labs.com: the plugin's two
  shaders unedited, `demo/waveform.js` a hand port of Controls.cpp, Waveform.cpp
  and the modulator phase (`ModPhase` and, from v0.2.1, the integrated `Phase`;
  Opacity first in the panel, as in the plugin), `demo/area-worker.js` the lattice Area solves off the
  main thread. A **mixer**: A is the kit's clip, B a second generated clip
  (the transport's `Clip B`). `demo/vendor/` is the shared kit -- do not edit
  it; it is copied in by `stoatworks-backend/resolume-demo/sync.sh wipe`.
  Serve with `python3 -m http.server` in `demo/`; deploy from the repo root
  with `cf-run npx wrangler deploy` (no build step); `.github/workflows/deploy.yml`
  also ships it on every push to main that touches more than docs. Change a
  shader, Controls.cpp or Waveform.cpp and the demo needs the same change --
  the checker catches only the shaders. See AGENTS.md, "The browser demo".

## Not done yet
- **On macOS, only Arena 7.29's REST listing and logging builds of v0.2.1** (next bullet). On Windows (Arena 7.27.1, llvmpipe,
  2026-09-23) the v0.1.0 CI build was probed by hand over REST: it loads from
  Extra Effects, is offered as a Blend Mode, initialises with a clean log, the
  layer's opacity drives `Opacity`, and index 0 (then Aspect Comp) is the one
  parameter hidden. No mixer frame was captured, so a correct render in
  Resolume is not claimed. Padded inputs and `SetTime` in ms were measured on
  genlock only; a one-input call is open.
- **v0.2.1 is proven by the harness; Arena has listed it and driven its
  Opacity.** Arena 7.29 on macOS, through REST: SW Wipe is listed among the
  layer blend modes, and selecting it lists 25 controls starting with Law;
  Opacity (index 0) is hidden, as Arena hides a mixer's first parameter; Aspect
  Comp is listed and reachable; Pattern and Aspect Comp take the values set and
  read them back. Logging builds (2026-11-29) saw the layer's fader and a 3 s
  SW Wipe transition reach Opacity, and in v0.2.0 reach it at index 4 while
  Aspect Comp at index 0 was never written after load. NOT checked: the
  picture. Nobody has watched it, and REST can't serve a mixer's picture. Windows:
  Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there. verify.sh's oxbow step (SW Wipe, WP01, a MIXER with two
  inputs, parameter 0 Opacity) and ofxprobe (loads, Transition and General,
  renders a Transition half-way, 0/0.5/1 differ, General with no frame rate at
  24 fps) pass.
- CI is green: the Windows DLL compiles with MSVC, and on the GPU-less macOS
  runner every suite passes on Apple's software renderer since `--area`
  allowed for the GL spec's 1 part in 10^5 (dd445f2; see AGENTS.md).
- No `Size` control (dropped, see AGENTS.md), no presets. No Arena presets
  either: the fleet's preset kit (`stoatworks-backend/resolume-presets`) can't
  yet list or check a mixer's presets in Arena, so v0.2.1 ships none.
- **The OpenFX build has been in one real host**: Resolve 21.1's Edit page,
  as a transition, with the clip order and the progress right (the lead,
  2026-10-03, and again after the Fusion fix). Fusion provides no frame rate
  on its clips, only on the effect, and the first build failed there;
  `framesPerSecond()` now catches every read, so in Fusion it reaches the
  effect's rate, and falls back to 24 only where a host reports none —
  checked under the test host's `--quirks fusion` (stricter: it withholds the
  effect's rate too), not yet in Fusion. Never read a host property in a
  render path without a catch. Vegas, Nuke and Natron untried.

## Diagnostics

`source/Diag.{h,cpp}` — log file only, no crash handler (this runs inside
Resolume). From v0.2.1 the folder and file are made on the first line logged
(InitGL's or SetHostInfo's), never by the constructor.

    ~/Library/Logs/wipe/wipe.YYYY-MM-DD.log
