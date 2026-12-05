# Wipe user guide

Wipe is **a 1970s vision mixer's pattern generator**, as an FFGL **mixer** for
[Resolume](https://resolume.com) Arena and Avenue and as an OpenFX
**transition** for DaVinci Resolve, Vegas, Nuke and Natron (see
[OpenFX](#openfx-resolve-vegas-nuke-and-natron)). In Resolume it wipes this layer
in over the layer below, and as a transition it wipes the next clip in over the last.

Either way, it makes every wipe the way the hardware did. There's no stored
picture of a shape, just a few waveforms (a horizontal ramp, a vertical ramp
and their parabolas) compared against the fader. Soft edges, borders, the wobble
of the modulator and the way a circle's edge is softer near its middle all come
from what that comparator does.

![A soft circle wipe with a modulated border, revealing one test card over another](hero.png)

*The repo's two test cards through the plugin: a Circle at Opacity 0.42 with a soft
edge, a gold border and the modulator on. Rendered by the offline harness
rather than captured from Resolume.*

> **Before you rely on this:** this is **v0.2.1**, and it's still early days.
> v0.2.0 added the OpenFX build (a transition for DaVinci Resolve, Vegas, Nuke
> and Natron); v0.2.1 makes Aspect Comp reachable in Resolume, where Arena hid
> it, and fixes how Wipe behaves there (see [Fader](#fader)). The pattern generator is measured, not just asserted. An offline harness
> drives the plugin itself with two inputs at two different sizes. A hard edge lands on its
> column with **0 pixels wrong**. A soft edge's position integrates to
> **0.0000 px** of where the fader puts it. In Area law every pattern's revealed
> area is within **0.33 px** of the fader. A circle's soft edge widens towards its
> centre exactly as the parabola predicts (**41.855 px** measured, 41.855
> predicted). The modulator's sine comes back at **16.0000 px** of 16. All 21
> controls the harness can sweep change the picture.
> On macOS, in Resolume Arena 7.29, SW Wipe v0.2.1 is listed among the layer blend modes, its
> 25 controls are listed starting with Law, Opacity is hidden as Arena hides a mixer's first
> control, and Pattern and Aspect Comp take the values set. Test builds that logged what Arena
> wrote showed the layer's opacity fader and a transition both reaching Opacity. Nobody has
> watched the picture there, and Arena's REST API can't show a mixer's picture.
> On Windows, a build of v0.1.0 loads in Resolume Arena 7.27.1, is offered as a layer's Blend
> Mode, is driven by the layer's opacity fader and hides only its first control, which was then
> Aspect Comp. That was on software rendering, and nobody has captured a picture of it inside
> Resolume, so it hasn't been shown to render correctly there yet. v0.2.1 on Windows:
> Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.
> The rest of what it assumes about how Resolume treats a mixer was measured on
> Genlock, the fleet's first mixer.
> **Try it on a spare layer first**, and please tell me about anything that misbehaves.
>
> This codebase was created with AI assistance, directed and reviewed by a human
> author.

---

## Installing

Download the build for your platform. For macOS there's a universal `.dmg` or
`.zip` (Apple silicon and Intel), **Developer ID-signed and notarised** so the bundle
just loads, and for Windows an x64 installer or `.zip`. Each of these
has one mixer in it, **SW Wipe** (the `wipe-ofx-` zips are the OpenFX build; see
[OpenFX](#openfx-resolve-vegas-nuke-and-natron)). Put it in Resolume's FFGL
folder, then restart Resolume:

```
macOS    ~/Documents/Resolume Arena/Extra Effects/
Windows  %USERPROFILE%\Documents\Resolume Arena\Extra Effects\
```

Avenue uses the same layout in its own folder. Yes, it's **Extra Effects**,
even though this is a mixer: Resolume has one FFGL plugin folder, and sources,
effects and mixers all load from it. There's no `Extra Mixers`.

A mixer doesn't appear in the effects browser. In Resolume it appears in a
layer's **Blend Mode** list, beside Resolume's own blend modes (the same list
Resolume uses for transitions). Choose **SW Wipe** as the blend mode of the upper
layer.

The Windows builds aren't code-signed. Plugin files aren't gated the way `.exe`
files are, so Resolume loads them as normal; only the installer trips SmartScreen,
once: **More info** → **Run anyway**.

---

## It is a mixer, not an effect

An effect gets one picture. A mixer gets two, and Wipe needs both:

| Input | In the code | What it is here |
|---|---|---|
| **A** | the layer below | What you wipe *from*. Shown in full at Opacity 0. |
| **B** | this layer | What you wipe *in*. Shown in full at Opacity 1. |

To patch it, put one clip on a layer and the clip you want to wipe in on the layer
**above** it. Then set the upper layer's **Blend Mode** to SW Wipe. Give it only
one picture and the plugin won't draw anything.

The two layers don't have to be the same size. Each input is read at its own
resolution, and every distance below is in pixels of the output picture.

---

## Start here

**The layer's opacity fader is the wipe.** Wipe's fader is a parameter called
**Opacity**, and Resolume drives a mixer parameter of that name from the layer's
own opacity fader. So once SW Wipe is the upper layer's blend mode, pull that
layer's opacity down and the layer below is wiped in; push it up and this layer is
wiped back in. At 0 you see only the layer below, at 1 only this layer, and in
between the wipe.

**Or use it as a transition.** SW Wipe is in the list Resolume uses for
transitions too. A transition drives the wipe: Resolume drives the control named
Opacity with the transition's progress, as it does with the layer's fader
(measured in Arena 7.29 on macOS). Nobody has watched the picture a transition
makes inside Resolume yet (Windows:
Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there), so try it before a show.

The defaults are a plain hard **Horizontal** wipe: at half way this layer fills
the left half and the layer below the right half, and as the fader rises the edge
travels to the right. Then, in this order:

1. **Pattern.** Try **Box** and **Circle**, which open from the centre, and
   **Clock**, which sweeps round from twelve.
2. **Softness.** Give the edge 16 pixels or so. On a Circle, notice the edge is
   softer when the circle is small than when it's large. That's not a bug.
3. **Border Width**, and the border colour. A second edge in a solid colour.
4. **Mod Amount.** The edge starts to wobble, and the wobble travels.

---

## Pattern

**Aspect Comp**: whether the generator corrects for the picture's shape. On, the
default, a Circle is round and a Box is square on screen. Off, the pattern is
drawn in the unit square and stretched to the picture, so on a 16:9 composition a
circle is an ellipse and a box is a rectangle, which is what an uncompensated
generator actually drew.

> **In Resolume, before v0.2.1, this control was missing.** Resolume Arena
> doesn't show a mixer's first control at all (measured on Genlock, whose first
> control vanished from the panel, and on Wipe in Arena 7.27.1 on Windows), and
> Aspect Comp used to be first, so it stayed on and couldn't be turned off. From
> v0.2.1 Opacity is first, so Aspect Comp shows in Resolume's panel like every
> other control, and the ellipse can be chosen there.

**Pattern**: the shape of the wipe. The default is **Horizontal**.

| Pattern | The waveform | What you see as the fader rises |
|---|---|---|
| **Horizontal** | the horizontal ramp | B comes in from the left edge, and the edge travels right. |
| **Vertical** | the vertical ramp | B comes in from the bottom, and the edge travels up. |
| **Box** | the larger of the two ramps (a non-additive mix) | a rectangle of B opens from the centre. |
| **Diamond** | the two ramps added | a diamond of B opens from the centre. |
| **Circle** | the two parabolas added | a circle of B opens from the centre. |
| **Clock** | the angle | B sweeps round clockwise from twelve o'clock. |
| **Matrix** | a threshold per cell | the picture is cut into a 32 × 18 grid and the cells switch to B one at a time, in a fixed scattered order. |

Whatever the pattern, the fader's range covers the picture: at 1 the last corner
has been reached, and at 0 nothing has started.

**Reverse**: runs the pattern the other way. It mirrors the waveform rather than
swapping the two pictures, so a reversed Box **closes**: B comes in from the edges
and a shrinking rectangle of A is left in the middle. A reversed Horizontal comes
in from the right, a reversed Vertical from the top, and a reversed Clock sweeps
anticlockwise from twelve.

**Flip-Flop**: reverses the pattern on alternate transitions. A transition is the
fader arriving at one end from the other. With Flip-Flop on, the direction flips
each time one completes, so on the way back the wipe doesn't run backwards: each
new picture arrives the same way as the last. Whether that's "from the centre" or
"from the edges" depends on which end the fader was resting at first. If it's the
wrong one, toggle **Reverse**. The first arrival at an end after the plugin is
created doesn't count, and turning Flip-Flop off clears it.

Under a Resolume **transition**, Flip-Flop doesn't alternate. Each transition runs
the fader from 0 to 1, and the jump back to 0 for the next one counts as arriving
at the other end, so every transition runs the same way. It does no harm; choose
the direction with **Reverse**.

---

## Fader

In Resolume's panel this group comes first from v0.2.1, before Pattern.

**Opacity**: the fader. 0 is all A, the layer below; 1 is all B, this layer. The
default is 0.5, but **in Resolume this is driven for you**: by the layer's
opacity fader when Wipe is the layer's blend mode, and by the transition's
progress when Wipe is a transition. Resolume finds it by its name, Opacity,
wherever it sits. It's Wipe's first control, which Resolume doesn't show, so
there's no Opacity slider of the mixer's own to move or automate. Use the
layer's fader, or a transition. (The binding to the layer's fader was measured
on Genlock and on Wipe in Arena 7.27.1 on Windows. In Arena 7.29 on macOS, test
builds that logged what Arena wrote saw the layer's fader and a transition both
reach Opacity, in v0.2.1 and in v0.2.0 too; v0.2.1's Opacity is hidden and the
other 25 controls are listed. Nobody has watched the picture there yet.
Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there. Whether the autopilot moves it hasn't been tried.)

Resolume saves a mixer's settings by name, so a composition saved with an older
version of Wipe loads with the same look, although the controls have moved.

At exactly 0 and exactly 1 the output is the untouched picture, bit for bit: no
soft edge, border or wobble can leak into an end stop.

**Law**: how the fader's position becomes the size of the wipe.

- **Edge**, the default, is what the hardware did: the comparator's level moves
  in a straight line with the fader. On a Horizontal wipe that's the same as
  the revealed area, but on the shapes that grow from the centre it isn't:
  at half way an edge-law Box has revealed about 44% of a 16:9 picture.
- **Area** chooses the level so the **area of B on screen is exactly the fader**,
  for every pattern, soft edge included. At half way, half the picture is B,
  whatever the shape. The level is solved on the CPU each time something
  changes; see [Performance](#performance).

---

## Edge

All four sizes here are **output pixels, measured on the Horizontal wipe**, from
0 to 64. On a Horizontal wipe 16 pixels is 16 pixels. Every other pattern
converts the same number through its own waveform, and then its edge follows the
waveform's slope. So a Box's sides match the Horizontal wipe, but a Circle's
edge is softer when the circle is small and sharper when it is large, because the
parabola is flatter near its centre. The harness measures that: at Softness 16 the
circle's edge is 41.9 pixels wide at a radius of 82 and 14.3 at a radius of 233.

Because the unit is a pixel, the same setting is half the share of the picture on
a 4K composition that it is at 1080p.

**Softness**: the width of the soft edge between A and B, from 0 to 64 pixels.
The default is 0, a hard cut. The edge is a straight ramp, so its 10–90% width is
0.8 of the setting.

**Border Width**: a band of solid colour at the edge, from 0 to 64 pixels. The
default is 0, which is no border at all. It sits on the A side of the edge, the
side the wipe is heading into.

**Border Softness**: the softness of the border's outer edge, from 0 to 64
pixels. The default is 0. It only does anything once Border Width is above 0.

**Border colour**: the colour of the border. The host sees it as three
parameters, **Border Red**, **Border Green** and **Border Blue**, and can show
them as one swatch. The default is white. The border is painted opaque, whatever
the alpha of the two pictures.

On the **Matrix** pattern there is no edge to measure, so Softness and the border
act on the order the cells switch in: a soft matrix fades each cell over a short
stretch of the fader instead of switching it, and a border paints the next few
cells due to switch in the border colour.

---

## Positioner

**Centre X** and **Centre Y**: where the pattern is centred, from 0 to 1 across
and up the picture. The default is the middle. 0, 0 is the bottom-left corner. It
moves **Box**, **Diamond**, **Circle** and **Clock**. The Horizontal and Vertical
wipes and the Matrix ignore it, as the hardware's did: on a plain ramp a
positioner only slides an edge the fader already slides.

**Rotation**: turns the pattern clockwise, from 0 to 360 degrees. The default is
0. It turns every pattern except the Matrix, so a rotated Horizontal wipe is an
angled wipe.

**Aspect**: the pattern's own width against its height, from 0.25 to 4 on a
geometric scale. The middle of the slider (the default) is 1. Towards the top the
pattern gets narrower, so a Box becomes a tall rectangle; towards the bottom it
gets wider. It doesn't affect the Matrix, and on a Horizontal or Vertical wipe it
only changes anything once the wipe is rotated.

---

## Modulation

The modulator adds a sine wave to the waveform, which makes the edge wobble. The
wobble runs down the picture on every pattern except Vertical, where it runs
across.

**Mod Amount**: how far the wobble pushes the edge, from 0 to 64 pixels, measured
the same way as Softness. The default is 0, which is off.

**Mod Frequency**: how many waves fit in the picture, from 0.5 to 32 on a
geometric scale. The default is about 2.6.

**Mod Speed**: how fast the wobble travels along the edge, from 0 to 4 cycles a
second. The default is a quarter of the way along, 1 cycle a second. At 0 it
stands still. It runs on Resolume's clock, which Arena sends to a mixer every
frame (measured on Genlock). From v0.2.1, turning Mod Speed while the wobble runs
changes how fast it travels, smoothly; before, the edge jumped, by whole cycles
once the mixer had been running a few minutes. And the wobble no longer jumps a
few frames after the mixer starts, when it switches to Resolume's clock.

**Multiple H** and **Multiple V**: run the waveforms 1 to 8 times over, so the
pattern repeats in cells. The default is 1 of each. Multiple V counts copies up
the picture. Multiple H counts copies across one picture *height's* worth of
width whenever Aspect Comp is on (the default), because the horizontal ramp is scaled for the picture's shape before it
wraps: that keeps the cells square, so on a 16:9 picture Multiple H of 4 gives
about seven copies across. With Aspect Comp off it's exactly N across, and a
circle's cells are stretched with the picture. A Horizontal wipe uses Multiple H only
and a Vertical wipe Multiple V only; a Box, Diamond or Circle is repeated in a
grid, each copy opening in its own cell; a Clock with Multiple H of N sweeps N
sectors at once; the Matrix multiplies its 32 × 18 grid by both.

---

## How it works: a waveform and a comparator

A vision mixer of the 1970s didn't store its wipes. It ran a few analogue
waveform generators at line and field rate: a horizontal ramp, a vertical ramp,
and the two parabolas. It combined them in a small matrix, adding them or taking
the larger, and compared the result against the level set by the fader. Where the
waveform was below the level you saw B; above it, A.

Wipe does the same for every pixel, and everything else follows from that:

- **Softness is the comparator's gain.** A low-gain comparator doesn't switch
  cleanly, and the width of its soft edge on screen depends on how steep the
  waveform is there. That's why a circle's edge is softer near its middle.
- **The border is a second comparator**, set a little above the first. The border
  is where the two disagree, so its width follows the waveform's slope too.
- **The modulator is a sine added to the waveform**, which is how the wobble
  control on a real generator worked.
- **A circle is an ellipse** unless the generator compensates for the picture's
  aspect. Real ones had to, and Aspect Comp is that correction.

The fader's two ends are special-cased: at 0 and 1 the plugin fetches one picture
and does nothing else.

---

## Performance

It's one pass with two texture reads. The worst figures from the offline harness
on an Apple M4 Max, on the Matrix pattern with softness, a border and the
modulator all on (the most work per pixel), were:

| | ms/frame | Share of a 60 fps frame |
|---|---|---|
| 1280×720 | 0.032 | 0.2% |
| 1920×1080 | 0.038 | 0.2% |
| 2560×1440 | 0.055 | 0.3% |
| 3840×2160 | 0.117 | 0.7% |

At this size the measurement itself costs about as much as the work, so take the
ceiling, not the average.

**Area law** adds a calculation on the CPU, on the frames where the fader or a
setting has changed. It's under 0.06 ms for any single pattern, but it grows with
the Multiples: about 2.8 ms for a Box at Multiple 8 × 8 and 7.8 ms for a Circle on
a quiet machine, and up to 16.9 ms for the Circle on a busy one. If a moving fader
stutters with both Multiples high, use Edge law. Before v0.2.1, inside a host the
calculation could run on every frame even when nothing had changed, which on tiled
circles (a Circle at Multiple 8 × 8, 1080p) cost up to about 7 ms a frame. It now
runs only when something changes.

No timing has been taken inside Resolume.

---

## If it looks wrong

**Only one of the two pictures shows.** The fader is at an end. In Resolume the
fader is the layer's opacity, not the Opacity slider in the mixer's panel.

**There's no Opacity slider, or moving it does nothing.** From v0.2.1 Resolume
doesn't show it, because it's the first control, and Resolume drives Opacity
itself, from the layer's opacity fader or a transition. Before v0.2.1 the slider
was there and Resolume overrode it. Use the layer's fader.

**A transition doesn't move the wipe.** In Arena 7.29 on macOS a transition
drives Opacity, in v0.2.0 and v0.2.1 alike (measured with test builds). If it
doesn't in yours, it's worth reporting, with your Resolume version.

**A control does nothing.** Some controls only act on some patterns: the
positioner on Box, Diamond, Circle and Clock; Border Softness and the border
colour only with a Border Width; Mod Frequency and Mod Speed only with a Mod
Amount.

**The mixer does nothing at all.** That's what a shader that fails to compile
looks like. (Before v0.2.1 it could also draw nothing, or draw added to or
clipped by what was there, when the host left face culling, blending or a
scissor switched on. It now switches those off while it draws, and gives the
host's graphics state back exactly as it found it.) The plugin writes a small log:

```
macOS    ~/Library/Logs/wipe/wipe.YYYY-MM-DD.log
Windows  %LOCALAPPDATA%\wipe\logs\wipe.YYYY-MM-DD.log
```

It records the build, the host's name and version and the file it was loaded
from, the GL vendor, renderer and version when it is put on a layer, and an error
line if the shader failed to compile. From v0.2.1 the folder and the file are made
with the first line logged, not when Resolume creates the mixer.

---

## OpenFX: Resolve, Vegas, Nuke and Natron

The OpenFX build is the same wipe as a **transition**. It's called **Wipe**,
in the **Stoatworks** group. Every control in this guide is there under the
same name and with the same range and default, except the ones listed below.

**Installing.** Download the `wipe-ofx-` zip for your platform (macOS universal,
Windows x64 or Linux x86_64; released from v0.2.0 on) and copy
`Wipe.ofx.bundle` into the system OpenFX folder, then restart the host:

```
macOS    /Library/OFX/Plugins/
Windows  C:\Program Files\Common Files\OFX\Plugins\
Linux    /usr/OFX/Plugins/
```

**Using it.** Put it between two clips as a transition. The clip before the cut
is **SourceFrom** and plays the part of A, the layer below; the clip after it is
**SourceTo** and plays B. The host drives the **Transition** control from 0 to 1
across the transition, which is this build's Opacity: at 0 you see only the
outgoing clip, at 1 only the incoming one, and in between the wipe. At exactly
0 and 1 the clip is passed through untouched.

In a host without transitions (Nuke, Natron, or Resolve's Fusion page), Wipe is
an effect with two inputs, SourceFrom and SourceTo. Wire both, and keyframe
**Transition** from 0 to 1 yourself.

**What's different:**

- **There's no Flip-Flop.** It works by remembering the previous transition,
  and each transition in a timeline is separate. Use **Reverse** on the
  transitions you want to run the other way. Reverse mirrors the pattern, so a
  Box closes instead of opening; it isn't the same as a host's own option to
  run a transition backwards.
- **The wobble follows the timeline.** Mod Speed moves the modulator by the
  time of the frame, so scrubbing shows it where playback will, and a render
  is the same every time. Resolve's Fusion page reports the frame rate on the
  effect but not on its clips; Mod Speed reads the effect's, and assumes
  24 fps only where a host reports none.
- **Sizes in pixels are full-resolution pixels.** A proxy or half-resolution
  preview draws them half as wide, so it looks the same. On an anamorphic
  format, Aspect Comp keeps a circle round as displayed.
- **The border colour is one colour control**, not three.
- **The Pattern group comes first**, then Fader. From v0.2.1 the Resolume build
  puts Fader first, because Resolume hides a mixer's first control; no
  OpenFX host does.
- **Area law is worked out for every frame.** It costs a few milliseconds at
  most, for a Circle with both Multiples at 8.

It renders on the CPU, on every core the host gives it: 2.8 to 6.4 ms a frame
at 1080p on an Apple M4 Max with eight threads, and 7.8 ms for a Circle with both
Multiples at 8 in Area law.

> **Where it's been tried.** The OpenFX build has been checked against the
> Resolume build pixel for pixel, and rendered through a test host's
> transition, where it matches to within one level in 255. In **DaVinci Resolve
> 21.1** it works as an Edit-page transition, the right way round. It hasn't
> been tried yet in Resolve's Fusion page, Vegas, Nuke or Natron. If the wipe
> runs the wrong way round in your host (it starts on the incoming clip),
> please tell me.

---

## Known limits

- **Opacity is hidden in Resolume, on purpose.** Arena doesn't show a mixer's
  first control, and the fader is the one control that can stay hidden, so from
  v0.2.1 Wipe puts Opacity there. Before v0.2.1 it was Aspect Comp, which
  Resolume hid (checked with Wipe in Arena 7.27.1 on Windows). v0.2.1 in Arena
  7.29 on macOS hides Opacity and lists Aspect Comp.
- **The fader is the layer's opacity, or the transition.** In Resolume, Opacity
  can't be set or automated separately. A transition drives it in Arena 7.29 on
  macOS (measured with test builds); the picture it makes hasn't been watched
  inside Resolume (Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there). Whether the autopilot moves it
  hasn't been tried.
- **Flip-Flop doesn't alternate under a transition** (see [Pattern](#pattern)).
- **Nobody has seen its picture inside Resolume.** On macOS, Arena 7.29 has only
  run it under its REST API and logging test builds, and REST can't show a
  mixer's picture. In
  Resolume on Windows it has run only on software rendering, and its picture
  there hasn't been captured. No graphics card but the Mac it was built on has
  run it.
- **Sizes are in pixels**, so a 4K edge is half the share of the picture of a
  1080p one.
- **Area law with the modulator on** gives the area of the wipe without the
  wobble.
- **Premultiplied alpha is assumed** for both pictures, and the border is opaque.
- **No Size control**, and no presets.
- **The OpenFX build has been tried only in DaVinci Resolve's Edit page.** See
  [OpenFX](#openfx-resolve-vegas-nuke-and-natron). It has no Flip-Flop, on
  purpose, and in a host that reports no frame rate Mod Speed assumes 24 fps
  (Resolve's Fusion page reports one on the effect, and Wipe reads it).
- **There is a browser demo** at [wipe-demo.stoatworks-labs.com](https://wipe-demo.stoatworks-labs.com).
  It's a port to a web page rather than the plugin: the shaders run in WebGL2 and any
  CPU half is rewritten in JavaScript. The page lists what it doesn't reproduce.

---

## About

The last group, **About**, carries a credit line (name, version, licence and
maker) and buttons that open this user guide, the project page, the source on
GitHub and the support page in your browser.

## Reporting something

[github.com/stoatworks-labs/wipe/issues](https://github.com/stoatworks-labs/wipe/issues).
A screenshot, your Resolume version, the pattern and Law, the composition's
resolution, and the day's log are usually enough for me to go on.
