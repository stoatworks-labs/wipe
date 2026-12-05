# Wipe

> **AI-assisted project.** This codebase was created with [Claude](https://claude.com/claude-code)
> (Anthropic), directed and reviewed by a human author. On macOS, Resolume Arena 7.29 lists
> v0.2.1 as a blend mode with its controls, and test builds that logged every value Arena wrote
> showed the layer's opacity fader and a transition both reaching its Opacity, but nobody has
> watched its picture there. On Windows, a build of v0.1.0 loads in Resolume Arena 7.27.1, turns
> up as a layer's Blend Mode and follows the layer's opacity fader, on software rendering, but
> nobody has captured a frame of its picture inside Resolume yet. Everything else is measured
> by an offline harness that drives the plugin class itself in a headless GL context, with
> **two** inputs at two different resolutions, and checks each claim against a closed form: a
> hard edge lands on its column **bitwise**, and a circle's soft edge widens towards its centre
> as the parabola predicts. v0.2.1 on Windows:
> Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there. The OpenFX build, a **transition**, works on the Edit page of
> **DaVinci Resolve 21.1** (checked by the lead, 2026-10-03) and hasn't been tried in Vegas, Nuke
> or Natron. The numbers are under [Status](#status). Check it in your own rig before you trust
> it in a show.

The analogue pattern generator out of a 1970s vision mixer, as an FFGL **mixer** for
[Resolume](https://resolume.com) Arena and Avenue, and as an OpenFX **transition** for
DaVinci Resolve, Vegas, Nuke and Natron. Box, diamond, circle, clock and the rest, made
the way the hardware made them: from a few waveforms and a comparator. No star
wipe, I'm afraid.

The [project page](https://stoatworks-labs.com/software/wipe/) has the downloads, the [user guide](https://stoatworks-labs.com/software/wipe/guide/) and the video.

![A soft circle wipe with a modulated border, revealing one test card over another](docs/hero.png)

<sub>The repo's two test cards through the plugin: a circle at Opacity 0.42
with a soft edge, a gold border and the modulator on. Rendered by `wptest`,
the offline harness, rather than captured from Resolume.</sub>

<!-- downloads:start -->

## Download

**[v0.2.1](https://github.com/stoatworks-labs/wipe/releases/tag/v0.2.1)** — prebuilt for macOS, Windows and Linux. Pick your platform:

<details>
<summary><b>macOS</b> — Universal (Apple Silicon + Intel)</summary>

| Build | Download | Size |
| --- | --- | --- |
| Universal (Apple Silicon + Intel) · .dmg disk image | [`wipe-0.2.1-macos-universal.dmg`](https://github.com/stoatworks-labs/wipe/releases/download/v0.2.1/wipe-0.2.1-macos-universal.dmg) | 223 KB |
| Universal (Apple Silicon + Intel) · .zip archive | [`wipe-macos-universal.zip`](https://github.com/stoatworks-labs/wipe/releases/latest/download/wipe-macos-universal.zip) | 177 KB |
| Universal (Apple Silicon + Intel) · .zip archive (OpenFX — Resolve, Vegas, Nuke) | [`wipe-ofx-macos-universal.zip`](https://github.com/stoatworks-labs/wipe/releases/latest/download/wipe-ofx-macos-universal.zip) | 252 KB |

</details>

<details>
<summary><b>Windows</b> — x64</summary>

| Build | Download | Size |
| --- | --- | --- |
| x64 · .exe installer | [`wipe-0.2.1-windows-x86_64-setup.exe`](https://github.com/stoatworks-labs/wipe/releases/download/v0.2.1/wipe-0.2.1-windows-x86_64-setup.exe) | 249 KB |
| x64 · .zip archive | [`wipe-windows-x86_64.zip`](https://github.com/stoatworks-labs/wipe/releases/latest/download/wipe-windows-x86_64.zip) | 114 KB |
| x64 · .zip archive (OpenFX — Resolve, Vegas, Nuke) | [`wipe-ofx-windows-x86_64.zip`](https://github.com/stoatworks-labs/wipe/releases/latest/download/wipe-ofx-windows-x86_64.zip) | 77 KB |

</details>

<details>
<summary><b>Linux</b> — x64</summary>

| Build | Download | Size |
| --- | --- | --- |
| x64 · .zip archive (OpenFX — Resolve, Vegas, Nuke) | [`wipe-ofx-linux-x86_64.zip`](https://github.com/stoatworks-labs/wipe/releases/latest/download/wipe-ofx-linux-x86_64.zip) | 718 KB |

</details>

All builds, checksums and release notes: [github.com/stoatworks-labs/wipe/releases](https://github.com/stoatworks-labs/wipe/releases).

macOS builds are signed and notarised and open normally. The Windows builds are unsigned, so SmartScreen warns once.

<!-- downloads:end -->

## Every wipe is a waveform and a comparator

A vision mixer of that era didn't store its wipes as pictures. It made them
live, from a few **analogue waveform generators** running at line and field
rate: a horizontal ramp, a vertical ramp, and horizontal and vertical
parabolas. It combined those in a small matrix (adding them, or taking the
larger with a non-additive mix, NAM) and compared the result against the
fader's level. Where the waveform was below the level you saw B; above it, A.

So every pattern in the menu is a formula in those two ramps, H and V:

| Pattern | Waveform |
| --- | --- |
| Horizontal, Vertical | H, or V |
| Box | NAM(\|H\|, \|V\|) |
| Diamond | \|H\| + \|V\| |
| Circle | H² + V² — the two parabolas, added |
| Clock | the angle, the one wipe that needed an arctangent generator |
| Matrix | a per-cell threshold order |

**What falls out of that**, without anything bolted on:

- **Softness is the comparator's gain.** A low-gain comparator is a soft edge
  whose width is set by the waveform's slope, so a circle's edge is softer
  near its middle than at its rim, because the parabola is flatter there. The
  harness measures it: at Softness 16 px the circle's 10–90% width is 41.9 px
  at a radius of 82 px and 14.3 px at 233, and both are the closed form.
- **The border is a second comparator** a little above the level, and its
  width varies around the pattern for the same reason.
- **Modulation is a sine added to the waveform**, which wobbles the edge the
  same way the modulator on a real generator did.
- **A circle is an ellipse** unless the generator compensates for the picture's
  aspect, as the real ones had to. `Aspect Comp` off reproduces the ellipse, and the
  harness asserts its axes.
- The **positioner** moves where the waveforms cross zero. **Multiple** runs
  them at N times the line rate.

**It's a mixer, not an effect.** It needs a layer below it: that layer is A,
and the clip on this layer is B, which the fader wipes in. It's the fleet's
second FFGL mixer, built to what the first one, genlock, measured in Arena. The
[user guide](docs/USER-GUIDE.md) covers installing it, picking it as a layer's
Blend Mode, and every control.

[![Wipe — a 1970s vision mixer's pattern generator, for Resolume](docs/video-thumb.png)](https://www.youtube.com/watch?v=HIclO2s5ylw)

*[Watch it](https://www.youtube.com/watch?v=HIclO2s5ylw) (55 seconds): a hard
Horizontal wipe, Box and Diamond, a soft Circle whose edge is softer near its
middle, a Clock with a border, a modulated edge, Multiple, and the positioner
turning a box as it opens. It's all the plugin's own output. An FFGL plugin
doesn't have a window to film, so the footage comes from this repo's offline
harness (`wptest --pipe`, driven by a cue sheet) rather than a recording of a
screen, and the clips are Resolume's bundled demo media.*

**[Try it in your browser](https://wipe-demo.stoatworks-labs.com).** It's the
plugin's own wipe shader ported to WebGL2, with its pattern frame and both
fader laws (the closed-form Area solve included) ported to JavaScript, wiping
between two generated clips with every control. It's a port, so it isn't quite
the plugin, and
[the page has its own list of what it doesn't reproduce](https://wipe-demo.stoatworks-labs.com).

## The controls

**Fader**: Opacity, and Law. **Opacity is the fader**: 0 is A, the layer below,
and 1 is B, this layer. From v0.2.1 it's the first parameter, on purpose:
Resolume Arena doesn't show a mixer's first parameter (measured on genlock, and
confirmed on Wipe), so whatever sits there can't be reached, and the fader is
the one control that can stay hidden. It's called Opacity on purpose too, and
the name is what matters: Resolume drives a mixer parameter of that name from
the **layer's opacity fader** (measured on genlock and on Wipe) and from a
transition (measured on Wipe in Arena 7.29 on macOS), wherever it sits. So the
layer's own fader, or a transition, drives the wipe, and there's no Opacity
slider of the mixer's own to set. *Edge* is what the
hardware did: the level is linear in the fader. *Area* chooses the level so
that the B area is exactly the fader, solved in closed form for every pattern.

**Pattern**: Aspect Comp, Pattern, Reverse, Flip-Flop (reverse on alternate
transitions: A box-wipes in, then B box-wipes in). Until v0.2.0 Aspect Comp
was first, where Resolume hid it; it now shows in Resolume's panel like every
control but Opacity.

**Edge**: Softness, Border Width, Border Softness, all in pixels on the
horizontal ramp (every other pattern's width follows its slope from there),
and the Border colour as a swatch.

**Positioner**: Centre X, Centre Y, Rotation, Aspect. The positioner moves
the closed patterns and the clock; the ramps and the matrix ignore it, as the
hardware's did.

**Modulation**: Mod Amount (pixels), Mod Frequency (cycles across the
picture), Mod Speed, and Multiple H / Multiple V (1–8).

The spec's `Size` control isn't here: in Edge law it would be the fader by
another name, and in Area law it cancels out exactly. See
[AGENTS.md](AGENTS.md).

## OpenFX — Resolve, Vegas, Nuke, Natron

The same wipe also builds as an OpenFX plugin, **Wipe** in the **Stoatworks**
group, and there it's a **transition**: drop it between two clips in DaVinci
Resolve or Vegas and the host's transition drives it. It's the same pattern
generator (the same C++ for the frame, both fader laws and the parameter
conversions, and the wipe shader mirrored in C++ and tested against the GLSL
pixel for pixel), rendered on the CPU across every core.

The OpenFX zip for your platform (`wipe-ofx-macos-universal.zip`,
`wipe-ofx-windows-x86_64.zip` or `wipe-ofx-linux-x86_64.zip`, released from
v0.2.0 on) holds `Wipe.ofx.bundle`. Copy it into the standard OpenFX folder,
then restart the host:

```
macOS    /Library/OFX/Plugins/
Windows  C:\Program Files\Common Files\OFX\Plugins\
Linux    /usr/OFX/Plugins/
```

**The two inputs and the fader** map straight across:

| FFGL (Resolume) | OpenFX (Transition context) |
| --- | --- |
| A, the layer below — all of it at Opacity 0 | **SourceFrom**, the outgoing clip — all of it at Transition 0 |
| B, this layer — all of it at Opacity 1 | **SourceTo**, the incoming clip — all of it at Transition 1 |
| `Opacity`, the fader | **`Transition`**, which the host animates 0 → 1 |

So a Box opens on the incoming clip exactly as far at Transition 0.3 as it
opens on B at Opacity 0.3, and at exactly 0 and 1 the host is told to pass the
one clip through untouched. The plugin also declares OpenFX's **General**
context with the same two inputs, for hosts that have no transitions (Nuke,
Natron, Resolve's Fusion page), where you wire both inputs yourself and
keyframe `Transition` like any other control.

**What's different from the FFGL build**, and why:

- **No Flip-Flop.** In Resolume it remembers which end the fader last rested at
  and reverses every other wipe. That's memory of the previous transition,
  and an OpenFX transition is its own instance with no previous one; the host
  also renders frames alone, out of order and on several threads. **Reverse**
  is there, which is all Flip-Flop ever toggled. (It mirrors the pattern; a
  host's own reverse control, where there is one, runs the transition
  backwards instead.)
- **The modulator runs on the timeline.** Mod Speed's phase is the frame's
  time × the speed, so any frame renders on its own and scrubbing shows the
  wobble where playback would. In Resolume the phase runs from the first frame
  the mixer drew, the only clock a live mixer has, and from v0.2.1 it adds up
  the speed frame by frame, so turning Mod Speed live changes the speed
  smoothly, which a frame rendered on its own can't do. **Resolve's Fusion page
  reports the frame rate on the effect but not on its clips; Mod Speed reads
  the effect's, and assumes 24 fps only where a host reports none.**
- **The Area law is solved every frame** rather than cached between frames;
  it costs under 0.1 ms for any single pattern, and about 7.5 ms for a Circle
  at Multiple 8 × 8.
- **The inputs are read pixel for pixel** in the host's coordinates, as OpenFX
  expects, where Resolume's mixer stretches each layer over the output. A host
  conforms both clips to the timeline first, and at the same size the two are
  the same reading.
- **Pixel sizes follow the render scale and the pixel aspect.** Softness,
  Border Width, Border Softness and Mod Amount are pixels of the full-size
  output, so a half-resolution proxy draws them half as wide; and Aspect Comp
  folds in the clip's pixel aspect, so a circle on an anamorphic format is
  round on the display.
- **The border colour is one colour control**, where FFGL declares Border Red,
  Green and Blue. **The Pattern group comes first**, then Fader: from v0.2.1
  the Resolume build puts Fader first, because Resolume hides a mixer's
  first parameter, and no OpenFX host does.
- Wipe has no audio path and no beat sync, so nothing else is missing.

**In DaVinci Resolve 21.1** (Studio, macOS; checked by the lead, 2026-10-03,
and again after the Fusion fix below) it works as an Edit-page transition: the
frames before it are exactly the outgoing clip and the frames after it exactly
the incoming one, and the progress is
linear: Resolve sends Transition ≈ (n + 0.5)/24 across a 24-frame transition,
never exactly 0 or 1. Its General context makes it a Fusion tool too, and
Fusion reports the frame rate on the effect but not on its clips; the first
build read a clip's, which is what made sibling ports fail to render there (Wipe
itself hasn't been run on the Fusion page), and this one reaches the
effect's (checked under a test host that is stricter than Fusion and withholds
the effect's rate too, not yet in Fusion itself). Not tried in Vegas, Nuke or
Natron. What else has been checked is in [Status](#status).

## Build

Needs CMake and the Resolume FFGL SDK, which is a submodule.

```bash
git clone --recursive https://github.com/stoatworks-labs/wipe
cd wipe
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
cmake --install build    # → ~/Documents/Resolume Arena/Extra Effects
```

macOS builds universal (arm64 + x86_64) by default. Add
`-DCMAKE_OSX_ARCHITECTURES=arm64` for a faster development build.

The same build makes the OpenFX plugin, `build/Wipe.ofx.bundle` (turn it off
with `-DBUILD_OFX=OFF`). `-DWIPE_BUILD_FFGL=OFF` builds the OpenFX plugin alone
with nothing but a compiler (no FFGL SDK, no GLEW), which is how the Linux
build is made.

The install path is **Extra Effects**, even though this is a mixer. Resolume has one
FFGL folder, and sources, effects and mixers all load from it: genlock, the
fleet's first mixer, was loaded from there by Resolume Arena 7.27.1 and offered
as a layer Blend Mode. (Before v0.1.0 this said `Extra Mixers`, which Arena never
reads.)

## Building and testing

The harness renders the plugin class itself, headless, with **two** inputs
(`--input-a` is A, the layer below; `--input-b` is B, this layer), which can be
different sizes, with different hardware padding, rendered to a third size.

    ./build/wptest --out /tmp/frame.png     both cards, through the plugin
    ./build/wptest --list                   every parameter, kind and default
    ./build/wptest --mixer                  two inputs, two MaxUVs, and the guards
    ./build/wptest --ends                   Opacity 0 IS A and 1 IS B, every pattern
    ./build/wptest --edge                   the edge where Edge law puts it; circle vs ellipse
    ./build/wptest --area                   the B area where Area law puts it, every pattern
    ./build/wptest --softness               the edge width follows the waveform's slope
    ./build/wptest --border                 so does the border's
    ./build/wptest --modulation             the wobble is the stated sine, and it travels
    ./build/wptest --flipflop               alternate transitions reverse
    ./build/wptest --names                  no long or repeated names; parameter 0 is Opacity, the order pinned
    ./build/wptest --host                   parameter 0 set by index IS the fader (a layout check)
    ./build/wptest --clock                  Resolume's clock in ms and in s, left to the vote: no jump
    ./build/wptest --speed                  turning Mod Speed changes the speed, not where the wobble is
    ./build/wptest --glstate                the host's GL state handed back; a dirty host gets the same picture
    ./build/wptest --construct              the first constructor is quick and touches no disk
    ./build/wptest --cache                  the Area law is solved when something changed, not every frame
    ./build/wptest --pipe --repeat 3 ...    any take drawn three times an instant, as Resolume draws
    ./build/wptest --cpu                    the OpenFX build's C++ shader against the GLSL, pixel for pixel
    ./build/wptest --cpu-bench              the OpenFX build's CPU render at 1080p
    ./build/wptest --bench                  720p through 4K
    ./build/wptest --pipe --pipe-src F      two raw RGBA streams in, frames out (filming, not a check)
    python3 tools/sweep.py                  no control is silently dead
    tools/verify.sh                         all of it, on a fresh universal build

Every pixel check runs at **two rasters**, 640×360 and 320×180 (`--glstate` and
`--cache` at 320×180), and every tolerance
comes from something physical (one pixel, one float ULP through the
comparator, the curvature of a parabola) rather than from whatever number this
machine happened to print first. Each pixel check carries a **negative control**: something it
must be able to reject, run every time. `tools/verify.sh` also draws a moving
take once and three times an instant, as Resolume draws its preview, output
and thumbnails, and requires the same bytes. [AGENTS.md](AGENTS.md) lists every
number and where it comes from.

## Status

**v0.2.1, and still early days.** v0.2.0 added the OpenFX build. v0.2.1 fixes
the Resolume build:

- **Aspect Comp can be reached in Resolume.** Arena hides a mixer's first
  parameter, and in v0.2.0 that was Aspect Comp, so nobody could turn it off.
  The wipe itself worked: Arena drives the control named Opacity, from the
  layer's fader and from transitions, wherever it sits. Opacity is now the
  first parameter, the one control that can stay hidden: the Fader group
  (Opacity and Law) moves to the front, and everything else keeps its order.
  Arena keys saved values by name, so compositions saved with an older
  version load the same. Aspect Comp now shows in Resolume's panel (Arena
  7.29 on macOS lists it and takes a value), and test builds in the same Arena
  saw the layer's opacity fader and a transition reach Opacity. Nobody has
  watched the picture there. Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.
- **Turning Mod Speed while the wobble runs changes its speed smoothly.**
  Before, the edge jumped: ten minutes in, a small turn of the knob moved the
  wobble by whole cycles. The OpenFX build keeps its phase as speed × time, so
  it can still be scrubbed.
- **The wobble no longer jumps a few frames after the mixer starts**, at the
  moment it switches to Resolume's clock. It used to leap to Resolume's own
  count of time since launch (88,113 s, a minute after Arena started).
- **Area law no longer solves again every frame when nothing changed.** Its
  cache compared two bytes of padding the host left on the stack, so it almost
  never hit. That saves up to about 7 ms a frame on tiled circles (Circle
  8 × 8 at 1080p).
- **It gives Resolume's graphics state back as it found it**, and draws
  correctly whatever the host leaves switched on (blending, a scissor, face
  culling). Adding it does no disk work: the log folder is made with the first
  line logged.
- **Flip-Flop doesn't alternate under a transition.** Each transition runs the
  fader from 0 to 1, and the jump back to 0 for the next counts as arriving at
  an end, so every transition runs the same way. Harmless; set the direction
  with Reverse.

Verified by measurement on an Apple M4 Max, macOS 26.4.1, 2026-09-23 (the
OpenFX rows 2026-10-03 and 04, and the rows marked v0.2.1 on this release's
code), at 640×360 **and** 320×180 unless stated:

| Check | Result |
| --- | --- |
| Two inputs, two sizes, two MaxUVs | A 200×120 of 256×256, B 96×70 of 128×128, out 320×200: **0 padding pixels** reached the picture, every quadrant within **0.000 of 255**, the marker within one source texel |
| The missing-input guards | a null input array, zero inputs, one input, a null A and a null B all return `FF_FAIL` without crashing |
| The fader's ends | Opacity 0 is A and Opacity 1 is B, **bitwise, on all seven patterns**, with softness, border, modulation, multiple, positioner and rotation all on |
| Edge law, whole pixel | a hard edge at column p·W: B left, A right, **0 pixels wrong** at three columns |
| Edge law, fractional | a soft edge at 160.5, 320.25, 480.75 px recovered by integration to **0.0000 px** (tolerance 0.02) |
| Circle vs ellipse | Aspect Comp on: eight radii agree to **0.0007 px**; off: axes in the ratio **1.7778** of the picture's 1.7778, diagonal within 0.001 px of the ellipse |
| Area law | every pattern's B area within **0.33 px of area** of the fader (continuous, 4× supersampled); the corner-free patterns also within **0.68 px** summed over the displayed pixels. Tolerance 1 px plus the GL spec's 1 part in 10^5 of the picture coordinate; on Apple's software renderer the worst is 1.50 px of 3.40 |
| Softness | horizontal 10–90% width **12.8000 px** of 12.8; on the circle **41.855 / 23.449 / 14.318 px** at three radii, each the parabola's closed form to 0.001 |
| Border | **12 red columns** from column 320, contiguous; soft, the red integrates to **12.0000 px**; on the circle 31.801 and 14.938 px at two radii against 31.800 and 14.938 |
| Modulation | amplitude **16.0000 px** of 16, RMS residual from a sine **0.0000 px**, and a quarter second at 1 Hz moves the phase by exactly −π/2 |
| Flip-Flop | four transitions in a row alternate the box bitwise; the first arrival at an end counts for nothing |
| Parameter 0, set by index | v0.2.1: parameter 0 set **by index**, 0 to 1 in tenths, is the wipe at that Opacity **bitwise**, all A at 0 and all B at 1, in both laws: a layout check that index 0 is the fader, for any host that drives a mixer's first parameter by index (Arena doesn't; it drives Opacity by name). Run against v0.2.0's order, the check reports the wipe standing still half way while the circle goes elliptical below 0.5: that's the harness setting Aspect Comp by index, not something Arena did |
| Parameter order | v0.2.1: Opacity first (default 0.5), then Law, then everything else in its old order, pinned by literal id; no name over 16 characters, none used twice |
| Resolume's clock | v0.2.1: left to the plugin to work out, in milliseconds from 88,113,550 (Arena on a Mac a minute after launch) and in seconds: no step over 0.25 s and no jump at the switch, and from then on it follows the host's clock to 1e-9 s |
| Mod Speed turned while running | v0.2.1: ten minutes in, 1 → 1.004 Hz moves the wobble by one frame's worth at the new speed, to 1e-9 cycles; v0.2.0's speed × time moved it **2.4 cycles** |
| Area-law cache | v0.2.1: **one** solve over nine identical frames with the stack scribbled before each; moving the fader solves again |
| GL state | v0.2.1: a host with its own program, textures and vertex array bound, unit 3 active, and blending, a scissor and face culling left on gets every piece of its state back after InitGL and after each frame, and the same picture as a clean host |
| Constructor | v0.2.1: the process's first constructor takes under 1 ms and makes no log folder, under a plain path and one a shell would have to quote; the first line logged makes it |
| Repeated draws | v0.2.1: a 40-frame take (Flip-Flop, Area law, the fader crossing both ends, Mod Speed ramping) drawn three times an instant, as Resolume draws its preview, output and thumbnails, is **byte-identical** to it drawn once; the same take at 20 fps differs |
| Mutation test | one character of the shipped GLSL (the comparator's 0.5 → 0.6) fails **five** checks; the circle built from \|H\|+\|V\| fails `--softness`; one MaxUV for both inputs fails `--mixer` |
| No dead controls | all **21** sweepable of the 26 parameters change the picture; the other five are the About block |
| macOS binary | universal (`x86_64 arm64`), exports `plugMain`, ad-hoc signs |
| Host metadata | `oxbow probe` reads **SW Wipe / WP01 / mixer / inputs 2..2**, parameter 0 **Opacity** (v0.2.0: Aspect Comp) |
| Resolume Arena 7.29, macOS, through its REST API and logging builds (v0.2.1) | listed among the layer blend modes; selecting it lists **25** controls starting with Law; Opacity (parameter 0) hidden, as Arena hides a mixer's first parameter; Aspect Comp listed; Pattern and Aspect Comp read back the values set. Test builds that logged every value Arena wrote: the layer's opacity fader and a 3 s SW Wipe transition reached Opacity; in v0.2.0 they reached Opacity at index 4, and Aspect Comp at index 0 was never written after load. The picture isn't checked: REST can't show a mixer's picture |
| Render cost | **0.03 ms/frame at 720p, 0.04 at 1080p, 0.12 at 4K** (0.7% of a 60 fps frame), worst of several runs. Area law adds a CPU solve on the frames where something changed: under 0.06 ms for any single pattern, **2.8 ms for a box at Multiple 8×8 and 7.8 ms for a circle** on a quiet machine (6.9 and 16.9 with other builds loading the CPU) |
| OpenFX: the C++ shader against the GLSL | `wptest --cpu`, eight settings covering every pattern, both laws, soft edge, border, positioner, rotation, aspect, Aspect Comp, Reverse, both Multiples and the modulator, six fader positions each, two rasters — 13,824,000 pixels: **65 differ by 1/255, none by more**, worst float difference 1.8e-5. On Apple's software renderer, which CI gets, it passes too, with every disagreement inside the GL spec's allowance for the picture coordinate or that renderer's own measured `sin` (1.1e-3 off). Negative controls: the CPU's edge moved one pixel fails **exactly one column**; one character changed in the C++ copy fails the four soft-edge settings |
| OpenFX through a Transition host | `Wipe.ofx` in a test host's Transition context against the FFGL plugin's GPU render, same cards, 8-bit: 18 renders across eight settings — **52 of 4,147,200 pixels differ, worst 1/255**; the same in float depth. Transition 0 and 1 are the two clips **bitwise**, rendered or passed through by isIdentity. A Box against the FFGL Circle (the control) differs on 68,212 px |
| OpenFX without a frame rate | Resolve's Fusion page reports none on its clips, only on the effect, and sibling ports that read a clip's failed to render there (the lead, Resolve 21.1); Wipe's first build read it the same way, and Wipe itself has not been run on the Fusion page. Under a test host stricter than Fusion, which withholds the effect's rate too (`--quirks fusion`): the first build fails with `kOfxStatErrMissingHostFeature` in the General and Transition contexts; this one renders, **byte-identical to a 24 fps render** and unlike a 25 fps one. Not yet re-run in Fusion itself |
| OpenFX determinism | frame 7 rendered alone, after frames 0–6, and after 20 and 3 in one instance: **byte-identical**; the 1 Hz modulator repeats every 25 frames at 25 fps |
| OpenFX render cost | **2.8 to 6.4 ms/frame at 1080p** on 8 threads (the test host's), 8-bit RGBA, median of nine; 7.8 ms for a Circle at Multiple 8×8 in Area law, which is the solve. One thread: 23 to 47 ms |
| OpenFX binary | universal (`x86_64 arm64`), exports `OfxGetPlugin`, plist names the binary on disk, ad-hoc signs; a host loads it as `com.stoatworks.wipe` with the Transition and General contexts |

Run `tools/verify.sh` before you believe any of it.

**macOS, v0.2.1 in Resolume Arena 7.29**, through its REST API: SW Wipe is
listed among the layer blend modes, and selecting it lists 25 controls,
starting with Law. Opacity (parameter 0) is hidden, as Arena hides a mixer's
first parameter. Aspect Comp is listed and can be reached. Pattern and Aspect
Comp take the values set and read them back. Temporary builds that logged
every value Arena wrote (2026-11-29) showed the layer's opacity fader and a
3 s SW Wipe transition both reaching Opacity. In v0.2.0 the same reached
Opacity at index 4, while Aspect Comp at index 0 was written once at load and
never again. What isn't checked: the picture. Nobody has watched it in Arena,
and Arena's REST API can't show a mixer's picture.

**Windows, in Resolume Arena 7.27.1** (win-lab, Mesa llvmpipe, no GPU,
2026-09-23). The fleet's Arena gate can't gate a mixer, so a CI build of v0.1.0
was probed by hand over Arena's REST API and the plugin's own log, as
genlock was. It loads from **Extra Effects**; Arena's log registers it as
`'SW Wipe' uid: WP01 category: 2` beside Resolume's own blend modes, and it is
offered in every layer's **Blend Mode** list. Set as layer 3's blend mode over a
still on layer 2, its log shows it initialised on Mesa llvmpipe (GL 4.5 Core),
loaded by Arena 7.27.1 build 15990 from Extra Effects, with no error line in
either log. Setting the **layer's** opacity to 0.3, 0.7 and 1.0 read back as the
mixer's `Opacity` 0.3, 0.7 and 1.0, and a write of 0.2 to the mixer's own
Opacity was overridden (it read back 1.0, the layer's): the layer's fader drives
the wipe, as designed. Writing Pattern = Circle over REST took. The mixer panel
showed **25 of the 26** declared parameters, and the one missing was **Aspect
Comp, then index 0**: Arena hides a mixer's first parameter, as it hid
genlock's, so Aspect Comp couldn't be reached. That's why v0.2.1 puts Opacity
there instead. No frame of the mixer's output was captured
(Arena's REST doesn't serve a mixer's picture), so I'm not claiming it renders
correctly inside Resolume. v0.2.1 on Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.

**Not done, and it's a long list.** On macOS Resolume has only run Wipe under
its REST API and logging test builds, and nobody has looked at its picture
inside Resolume on either platform. That Arena hands a mixer both inputs
**padded** and calls `SetTime` **every frame, in milliseconds** (so the
modulator will travel) was measured on genlock and hasn't been re-checked on
Wipe. A transition drives `Opacity` in Arena 7.29 on macOS, but nobody has
watched the wipe it makes. Whether the autopilot moves `Opacity`, or Arena
ever calls a mixer with one input, is still open. CI runs on GitHub and was green on v0.2.0: the Windows DLL
compiles with MSVC, and on the GPU-less macOS runner the suites and the control
sweep pass on Apple's software renderer. v0.2.1 has sixteen suites, and CI runs
them all. `--area` failed there at first: the software
renderer interpolates picture coordinates only to the GL spec's 1 part in
10^5, which is 2.3 px of area on a 640×360 vertical wipe, and the check had
allowed one pixel. The check was wrong rather than the plugin, so its tolerance
now includes that allowance, and `tools/verify.sh` runs every suite on the same
software renderer locally. Nothing has run on a **GPU other than this
Mac's**. The spec's `Size` control was dropped, for the reason given above.
Area law with both Multiples high is the one setting whose CPU cost is worth
knowing about. There are **no presets**. The OpenFX build has been in **one
real host**, DaVinci Resolve 21.1 on macOS, as an Edit-page transition, where
the clip order and the progress are right (checked by the lead, and again
after the Fusion fix); the Fusion fix is so far checked only against a test
host that withholds the frame rate everywhere, stricter than Fusion, and
Vegas, Nuke and Natron are untried. Its Windows and Linux builds are compiled
and (Linux) load-tested on Rocky 8 in CI, and haven't rendered a frame. The
[browser demo](https://wipe-demo.stoatworks-labs.com) is a port, not the plugin.
The [user guide](docs/USER-GUIDE.md) covers every control, and the About
block's fourth button opens it.

[AGENTS.md](AGENTS.md) has the full list of what's assumed rather than
measured, the open questions, and the traps.

<!-- attributions:start -->
This project is built on other people's work — see [ATTRIBUTIONS.md](ATTRIBUTIONS.md).
<!-- attributions:end -->

## Licence

MIT — see [LICENSE](LICENSE).
