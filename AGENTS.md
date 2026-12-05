# wipe — orientation for another LLM (or a newcomer)

**What it is:** an FFGL 2.1 **mixer** for Resolume Arena/Avenue that makes its
wipes the way a 1970s vision mixer did: from waveforms and a comparator, not
from pictures. C++17 + GLSL 4.10, CMake, universal macOS `.bundle` and a
Windows `.dll`; and the same wipe as an OpenFX **transition**
(`Wipe.ofx.bundle`, macOS/Windows/Linux, CPU render) — see "The OpenFX build"
below. MIT. Home `github.com/stoatworks-labs/wipe`, released v0.1.0
(2026-09-23); v0.2.0 adds the OpenFX build. **v0.2.1** puts Opacity at index
0, which Arena hides, so Aspect Comp (v0.2.0's index 0) can be reached, and
carries the fixes under "Resolume's habits, found for v0.2.1" in the traps. It
ships no Arena presets (see "Decisions"). v0.2.1 in Arena 7.29 on macOS:
through REST, listed among the layer blend modes, 25 controls from Law,
Opacity (index 0) hidden, Aspect Comp listed and reachable, Pattern and Aspect
Comp read back what was set; through logging builds, the layer's fader and a
transition reach Opacity by name. The picture is unwatched (see "v0.2.1 in
Arena" below). v0.2.1 on Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.
genlock, the fleet's first mixer, was measured in Arena 7.27.1 (Windows,
2026-09-23), and this build was corrected to what that session measured; Wipe
itself was then probed in the same Arena the same day — see "What genlock
measured in Arena" and "What Wipe showed in Arena" below.

`CLAUDE.md` is the command reference. This file is the *why*: the idea, every
number in the harness and where it comes from, the traps this build actually
hit, what is verified and what is assumed, and the decisions taken without
asking.

For how an FFGL mixer behaves at the ABI — the type being one argument, the
input count being a separate declaration, which base class and why, what
Resolume does and does not do — read genlock's `AGENTS.md`
(**`~/Projects/resolume/genlock/AGENTS.md`**, the released repo; `~/dev/genlock`
is an older local copy that predates the Arena run). Nothing here contradicts
it; what this build learned *beyond* it is under "The traps".

---

## The one idea

**Every wipe is a waveform and a comparator.**

A vision mixer of that era did not store its wipes. It ran a few analogue
waveform generators at line and field rate — a horizontal ramp H, a vertical
ramp V, and the two parabolas H² and V² — combined them in a small matrix, and
compared the result W against the fader's level. Below the level: B. Above it:
A. So:

    Horizontal   W = H                    H = q.x + 0.5
    Vertical     W = V                    V = q.y + 0.5
    Box          W = NAM( |H|, |V| ) / R  the larger of the two ramps
    Diamond      W = ( |H| + |V| ) / R    the two ramps added
    Circle       W = ( H² + V² ) / R²     the two parabolas added
    Clock        W = angle( q ) / 2π      clockwise from twelve
    Matrix       W = rank( cell ) / N     a per-cell threshold order

where `q` is picture space moved to the positioner, scaled by the aspect
compensation and the pattern aspect, and rotated (`Waveform.h`); with Multiple
N ≥ 2 the ramps wrap N times. R is the farthest picture corner in the pattern's
own norm, so W runs 0..1 from the centre to that corner and the fader's end
covers the picture; with Multiple on, R is the half-cell.

Everything else is a consequence:

- **Softness is the comparator's gain.** The key is
  `clamp( 0.5 + ( level − W ) / softW )`, a linear clip. Its width on screen is
  `softW / |∇W|`, so it follows the waveform's slope — and a parabola's slope
  grows with radius, so a circle's edge is softer near its middle. Measured:
  41.9 px at r = 82, 14.3 px at r = 233, both the closed form.
- **The border is a second comparator** at `level + borderW`, and the border is
  where the two disagree. Same slope dependence, same measurement.
- **Modulation is a sine added to W**, down the picture (across it for the
  vertical wipe), with its phase advanced by the clock.
- **A circle is an ellipse** unless `Aspect Comp` scales q.x by the picture's
  aspect first, as a real generator had to.

The comparator level is where the two laws differ. **Edge law** is the
hardware's: `level = wMin + p ( wMax − wMin )`, linear in the fader over the
waveform's range across the picture. **Area law** solves for the level at
which the *soft* B area — the mean of the hard area over the comparator's band,
which is exactly the integral of the key — equals the fader. Every pattern has
that area in closed form: half-plane, polygon and disc clipping against the
picture's parallelogram in q-space (`Waveform.cpp`), wedges for the clock, a
sum over ranks for the matrix. Bisection to 1e-10 in level. There is no table.

The fader's ends are a **branch**: `Opacity ≤ 0` fetches A, `≥ 1` fetches B,
and nothing else runs, so neither a soft edge nor a border can leak into an end
stop. That is what makes `--ends` a bitwise claim.

---

## Every number in the harness

Every pixel check runs at **640×360 and 320×180** (v0.2.1's `--glstate` and
`--cache` at 320×180 only; `--clock` and `--construct` read no pixels), and
each tolerance is derived from something physical, never fitted. The measurements go through a **float
framebuffer**: an 8-bit readback quantises every partial pixel to 1/255 and,
on an axis-aligned edge, does it identically on every row, so the error is
systematic and does not average out.

| Check | The number | Where it comes from |
|---|---|---|
| `--mixer` | genlock's numbers exactly | Same rig, same cards, same three assertions per input, plus a mid-fader render that fetches both inputs through the wipe. See genlock's AGENTS.md. |
| `--ends` | **zero bytes**, 7 patterns × 2 ends × 2 rasters | A branch on a uniform, then a fetch at the pixel's own texel centre with MaxUV 1: `mix` never runs. Rendered with softness, border, modulation, Multiple 2, an off-centre positioner and a rotation all on, so anything that could leak has the chance. Negative control: half way is neither card (>1 code from each). |
| `--edge` whole pixel | **zero pixels wrong** | A hard comparator with the edge at column p·W, on pixel centres: every pixel is wholly B or wholly A. Three columns. |
| `--edge` fractional | **0.02 px**, derived bound 1.5e-3 px | The soft edge's position is the sum of the key along the row — a linear functional, so it translates exactly. The only error is float32 through the comparator over the ~10 partial columns: (softPx+2) · 2⁻²³ · W · 2. The check asserts bound × 3 ≤ tolerance. Measured 0.0000. Negative control: the sum is not a whole column. |
| `--edge` circle | **0.05 px** spread over eight radii | The 50% crossing along a ray of pixel centres from the positioner (put on a pixel centre), by interpolation. The key along a ray is quadratic in r, so the interpolation bias is ≤ 1/(8r) px per crossing — asserted ≤ tol/3 — and the spread cancels most of it anyway. Measured 0.0007 and 0.0011. |
| `--edge` ellipse | axes ratio within 2·tol/r_y; diagonal within 0.05 px | With Aspect Comp off the level set in the unit square is a circle, so on screen it is an ellipse with axes in the picture's ratio, and its 45° radius is the ellipse's polar form of the two measured axes. Negative control: the axes differ by 63 px. |
| `--area` continuous | **1 px of area + the GL's allowance**, at the test raster, judged per fader position | The sum of the key over a 4× supersampled render of the same geometry (softness scaled with it). The solver is exact to 1e-10 in level; the band quadrature to 1e-10/softW; the pixel sum's own error is the sum-vs-integral residual of a piecewise-linear key, which is what the supersample is for (see the trap) — that is the 1 px. The GL's allowance is the OpenGL 4.1 core spec's own precision (§2.1.1: results "accurate to about 1 part in 10^5"), applied to the interpolated `uv` the waveform is drawn from: each axis may be off by ε = 1e-5, which moves an edge element with normal n by \|nₓ\|·ε·W + \|n_y\|·ε·H pixels. Integrated along the edge that is ε·∫(\|nₓ\|W + \|n_y\|H)dl, and by the co-area formula that integral is Σ(\|Δₓk\|·W + \|Δ_yk\|·H) over the rendered key — read off the picture, so no per-pattern perimeter formula can drift from what was drawn — plus ε per pixel inside the band for the comparator's own arithmetic. A vertical wipe at 640×360: 1e-5 × 640 × 360 = 2.3 px. Worst on this Mac's GPU 0.33 px (Box 2×2); worst on Apple's software renderer 1.504 px of 3.40 (Vertical). See the trap. |
| `--area` resolution | every tolerance **under a quarter-pixel shift** of its own edge | The negative control on the allowance: a one-pixel shift of the whole edge moves the area by the edge's length in pixels (co-area again, Euclidean gradient), and the spec's share of that is only 1e-5 × 640 = 0.006. Asserted per case and position; the coarsest is the plain Horizontal wipe, 3.33 px of tolerance against a quarter-pixel shift of 89.8 px. Mutation-checked: the fader off by 1 part in 10⁴ (18 px) fails 17 of the 22 cases on the software renderer. |
| `--area` displayed | **1 px**, corner-free patterns only | The same sum over the plain pixel centres. Softness is **8 px, an integer**, so on an axis-aligned edge the two kinks of the linear ramp sit at the same fractional phase and Euler–Maclaurin cancels exactly; on a curved edge the phases are spread and the residual is ~1/(8w) per unit length with random sign. A soft box **corner** is a 45° kink over a w×w patch and carries ~0.1 px each — four corners give 0.3–0.5 px — and a 45° **edge** projects the pixel centres onto its normal as a single-phase lattice, so the diamond and the 2×2 lattice are measured continuous-only and say so. Worst 0.68 px (Circle at 320×180). |
| `--area` negative | Edge law on the box is **> 100 px** off | Level linear in the fader gives 0.4445 of the picture at 0.5, 12,778 px from the fader: the check tells the two laws apart. |
| `--softness` horizontal | **0.02 px** | 10–90% crossings on a linear ramp, exact by interpolation; 0.8 × the stated width because the comparator is a linear clip. Measured 12.8000 of 12.8. At Softness 0, **0 partial pixels**. |
| `--softness` circle | **0.05 px** at three radii, bound 2/(8r) | Predicted from the plugin's own softW and R: r_k = R √( level − softW ( k − ½ ) ). The check is whether the *widths at three radii* follow that; the "slope alone" figure is printed beside it to show the first-order estimate and how far it sits from the closed form near the centre. Negative control: a uniform width — what \|H\|+\|V\| or a plain radius would give — is rejected by 27 px. |
| `--border` hard | **12 columns**, contiguous, from column W/2 | Two hard comparators 12 px apart on a unit-slope ramp. Counted, not summed. |
| `--border` soft | **0.02 px** | The border fraction per pixel is red − green (A black, B white, border red), and its integral along the row is the border's width whatever the two softnesses are, provided the outer comparator stays above the inner one (asserted by the settings). Measured 12.0000. |
| `--border` circle | **0.05 px** at two radii | The inner comparator's 50% and the outer's, the outer recovered as key + border from the two channels (red alone is a blend of three). Closed form R( √(level+bW) − √level ). Negative control: a constant width is rejected. |
| `--modulation` amplitude | **0.02 px** | Edge per row by integration, projected onto the stated frequency. Four whole cycles over the rows makes the projection of a pure sine at pixel centres exact. Measured 16.0000 of 16. |
| `--modulation` shape | RMS residual **0.02 px** | After removing the fitted sine; a triangle wave would leave 1.6 px. Measured 0.0000. Negative control: at 3 cycles the projection is 0. |
| `--modulation` travel | **0.02/16 rad** | The edge moves by −m sin( 2πfv − 2πφ ), so its fitted phase is π − 2πφ and a quarter second at 1 Hz is −π/2 = 3π/2 mod 2π. Asserted against that AND against the plugin's own reduced phase (0.250000). |
| `--flipflop` | **zero bytes**, four transitions | Each arrival at an end from the other end flips the direction; the box after an odd transition is the Reverse-on box bitwise, after an even one the Reverse-off box. The first arrival counts for nothing; with Flip-Flop off nothing counts. |
| `--names` | **0** names over 16 characters, **0** used twice, index 0 `Opacity` (standard, default 0.5), ids 0..20 in order | FFGL's 16-byte name. Arena keys saved values by name, so a duplicate makes one control unreachable. The order is pinned by a table of **literal** ids, because everything else in the harness looks a control up by name or by its enum, which move with the code and would pass any reorder. |
| `--host` (v0.2.1) | **one code on at most 8 bytes of a frame**, 11 positions × 2 laws × 2 rasters; zero on this Mac's GPU and its software renderer | Index 0 set **by index**, 0 to 1 in tenths, against a second instance whose `Opacity` is set by name, on a soft circle (Aspect Comp is what keeps it round, so a fader that moved Aspect Comp instead would show). At 0 it is A and at 1 B, bitwise, and every tenth moves the picture. A layout check for any host that drives a mixer's first parameter by index; Arena does not, it drives `Opacity` by name. Run against v0.2.0's order, the check reports the wipe standing at its default half way while the circle goes elliptical below 0.5: the harness setting Aspect Comp by index, not something Arena did. Negative controls: the reference moves with its Opacity too, so "the same" cannot pass by both standing still; and a fader one tenth away moves at least 2,250 bytes by more than one code (320×180, Edge law), so the allowance of 8 cannot hide a fader that is anywhere else. The allowance is for a renderer that does not repeat itself: see the trap "GitHub's runner does not draw the same frame twice". Mutation-checked: driving index 2 instead fails all four cases, 247 codes on 93,748 bytes or more. |
| `--clock` (v0.2.1) | the unit settles; every step in [0, 0.25 s); `elapsed` < 1 s after 24 frames; on the host's step to **1e-9** once settled | The unit left to the vote, as a host leaves it, so the 24 frames are paced in real time at 60 fps (the vote compares the host's step with the wall). From 88,113,550 ms (genlock's reading of a Mac Arena 7.29 a minute after launch) and again in seconds. 0.25 s is a scheduler's worst step with room; 1e-9 against ~1e-11, a step through an 88,113 s offset in double. v0.2.0 jumped to the host's absolute time on the frame the unit settled. No pixels, no negative control. |
| `--speed` (v0.2.1) | the phase moves by one frame at the new speed to **1e-9** cycles; the fitted edge by the same within 0.02/16 rad, amplitude within 0.02 px | 600 s at 1 Hz, then Mod Speed 0.25 → 0.251 (1 → 1.004 Hz) for one frame. `--modulation`'s fit and tolerances, Mod Frequency 0.5 (four cycles). Negative control: speed × elapsed, v0.2.0's phase, is more than 0.01 cycles off (it is 2.4). |
| `--glstate` (v0.2.1) | every piece of the host's state equal after InitGL and after each draw; **zero codes** against a clean context | A dirty host: its own program, vertex array, array buffer and textures on every unit the plugin binds, unit 3 active, the read framebuffer, viewport, clear colour, both alignments and the blend equation. InitGL on a second instance, then five draws: bindings only, additive blending left on, a scissor over a quarter of the picture, every face culled, all at once. Negative control: the framebuffer held another picture before the draw. 320×180. |
| `--construct` (v0.2.1) | the process's first constructor < **1 ms**; no log folder after two constructors; the first line logged makes it | Run in a child (`--construct-probe DIR`, internal) so its constructor really is the process's first, against a plain folder and one whose name a shell would have to quote. 1 ms is a third of the fastest `mkdir -p` the fleet's slow constructors took. No GL. |
| `--cache` (v0.2.1) | **one** Area solve over nine identical frames | Circle, Area law, 2×2, soft, the stack scribbled **immediately before** each ProcessOpenGL, as the host's own calls do between frames. Negative control: moving the fader solves again. 320×180. |
| repeat (verify.sh, v0.2.1) | `cmp`, 40 frames | A take through `--pipe` at 320×180 (Circle, Area law, soft, a border, Flip-Flop, the fader crossing both ends, Mod Speed ramping 0.2 → 0.9) drawn once and `--repeat 3` per host instant: byte-identical. Negative control: the same take at 20 fps, what a per-call integrator would see, must differ. |
| `--cpu` | **zero failures**; reported: 65 of 13,824,000 px differ by 1/255, none by more, worst float 1.8e-5 (GPU) | The OpenFX build's C++ shader, `Shade`, against the GLSL on a float framebuffer: eight settings × six fader positions × both rasters, the CPU fed by the same `BeginPass`/`LevelFor`/`UniformsFor` path WipeOFX.cpp takes. Off the edges a pixel must agree to 1/1024 — float32 through the same formulae; a few ULPs of w through the softest comparator (3.2 px) is ~3e-4. On an edge the GPU may be anything the CPU gives inside the GL spec's 1e-5 allowance on `uv` (the `--area` figure), applied to everything the shader does with uv — the waveform AND both bilinear fetches — and, with the modulator on, inside ModW × this renderer's own `sin` error, which the check MEASURES with a one-pass render of the modulator's expression (GLSL sets no precision for sin; GLSL ES's 2^-11 covers [-π, π] only). GPU: sin 1.1e-7 off, no pixel needs any allowance. Software renderer: sin 1.1e-3 off, 667 edge pixels inside the allowances, 0 failures. Negative controls: the CPU's level one pixel on fails **exactly one column** (360 of 360); the CPU on the wrong pattern fails 115,194 px. Mutation-checked: the C++ comparator's 0.5 → 0.6 fails the four soft-edge settings and none of the hard ones. |
| `--pipe` | not asserted | A filming mode in genlock's shape (`gltest --pipe`, e10444b): stdin is A, `--pipe-src` B, cues through the plugin's own setter, `SetTime` in milliseconds as Arena sends it. Verified by an ffmpeg round trip at 640×360 with B from a FIFO at 480×270: an `Opacity` ramp 0→1 opens a circle from all-A to all-B, a held Opacity with Mod Amount on changes the picture frame to frame (the clock moves), 2.5 frames on stdin give 2 out, and a misspelled cue is refused. |
| `--bench` | not asserted | No threshold is worth asserting on somebody else's GPU. The Area-law solve is timed beside it because it is the one cost that is not trivial. |

**Negative controls actually run, on the committed tree (2026-09-23):**

- **Mutation test.** One character of the shipped GLSL — the comparator's
  `0.5` became `0.6` — failed `--edge`, `--area`, `--softness`, `--border` and
  `--modulation`, and correctly did not fail `--ends`, `--flipflop` or
  `--mixer`, none of which exercise the comparator's midpoint. That is the
  proof the harness drives the shaders it ships. Reverted with `git checkout`
  of the committed file, and `touch`ed against the same-second make trap.
- **Circle built from \|H\|+\|V\|** instead of the parabolas: `--softness`
  fails (the widths at three radii no longer follow the closed form),
  `--border`, `--edge` and `--area` fail with it.
- **One MaxUV for both inputs** (B fetched through A's, the genlock trap):
  `--mixer` fails — 2,400 sentinel pixels, quadrants 19.2 codes off, the marker
  0.077 of the picture away. `--ends` still passes, because at matched rasters
  the two MaxUVs are both 1; that is why `--mixer` exists.

**Would this hold on another rasteriser, at another raster?** One line per
check:

- `--mixer`: yes — constant regions, one source texel, as genlock argued.
- `--ends`: yes — a branch and a texel-centre fetch; the only rasteriser
  dependence is whether GL_LINEAR at an exact texel centre returns the texel,
  which the 8-bit rounding forgives.
- `--edge` whole: yes — pixel centres at (x+½)/W against a level that is p·W/W;
  the comparison is float32 with margins of half a pixel.
- `--edge` fractional and `--modulation`: yes — the integral is a linear
  functional; the bound is float32 arithmetic the spec guarantees.
- `--edge` circle, `--softness`, `--border` circle: yes — crossings by
  interpolation with a curvature bound stated in pixels of *this* raster and
  asserted ≤ tol/3; at 320×180 the bound doubles and still fits.
- `--area` continuous: yes, now — the pixel sum's residual is the geometry's,
  and the 4× supersample puts it under 0.4 px; what the RASTERISER may add is
  the spec's 1 part in 10^5 of `uv`, which is in the tolerance by derivation
  and was not before (see the trap).
- `--area` displayed: only for the corner-free cases, and only with an integer
  softness width — which is stated, and which is why the diamond and the
  lattice are not in it.
- `--flipflop`: yes — bitwise comparison of two renders of the same plugin.
- `--host`, `--cache` and verify.sh's repeat step: yes — the same plugin
  against itself, or a count of solves. `--host` allows one code on 8 bytes,
  because GitHub's runner does not draw the same frame twice (see the trap).
- `--glstate`: this driver only; GL state is API, not raster, and its picture
  half is the same plugin against itself.
- `--speed`: as `--modulation`.
- `--clock`, `--construct`: no rasteriser enters. `--clock` is paced in real
  time, so a loaded machine can only push a step towards its 0.25 s bound.
- Apple's software renderer — what GitHub's GPU-less macOS runner falls back
  to — is selectable on this Mac with `WPTEST_RENDERER=software`
  (`kCGLPFARendererID` = `kCGLRendererGenericFloatID`), and it reproduces the
  runner's numbers to the last printed digit. `tools/verify.sh` runs every
  suite on it as well as on the GPU, so a check calibrated on the GPU fails
  here first.
- What has NOT been proved: any of this on llvmpipe (Mesa) or on a GPU other
  than this Mac's.

---

## The traps

Ordered by how much time they cost.

**A zero-width border is not no border.** The border is `outer − key` where
`outer` is a second comparator at `level + borderW`. At `borderW = 0` with the
border's softness at 0, `outer` is a hard step at the *same* level as the soft
`key`, and the two disagree across the whole soft edge: the border colour
(white by default) was being painted into every soft edge, shifting it 0.2 px
towards A and narrowing every measured width by 1.7%. Two comparators of
different gain at one level really do that on hardware. The shader now skips
the second comparator when `BorderW` is 0. Found by `--edge`'s integral, which
is why that check integrates rather than eyeballs.

**GitHub's runner does not draw the same frame twice.** `--host` asked for two
instances to agree bitwise, passed here on the GPU and on
`WPTEST_RENDERER=software` (35 runs, no failure), and failed both of v0.2.1's
pushes to main on the GPU-less macos-15 runner by one code. A diagnostic build
there (run 47543733547, forty passes of `--host`) showed ONE instance,
re-drawing the same frame with the same level to 17 digits, differing from its
own first render by one code on one or two bytes: always the same few pixels of
the soft edge (477,219 and 480,62 at 640×360; 231,54 and 241,139 at 320×180),
landing either side of a rounding step from run to run. So this is the one
place `WPTEST_RENDERER=software` here does NOT reproduce the runner; why the
runner's renderer does it was not found. The check now allows one code on 8
bytes of a frame, with a negative control that a fader a tenth away moves
hundreds of times that. Nothing in `source/` changed. `--flipflop` compares
renders bitwise too and has never failed there; its picture is a hard-edged
box on flat fields, which has no value near a rounding step. If it goes red by
a single code on the runner and nowhere else, this is the first thing to rule
out.

**The software renderer's `uv` is good to 1 part in 10^5, and 1e-5 of the
picture is more than a pixel.** CI's first runs failed `--area` on GitHub's
GPU-less macOS runner: Vertical, Box, Box reversed and Clock 1.04–1.50 px of
continuous area off the fader at 640×360 against a one-pixel tolerance, while
the displayed area stayed within 0.5 px and 320×180 passed. Reproduced here to
the digit with `WPTEST_RENDERER=software`. Hard edges are exact there; soft
edges are not, and a vertical wipe shows why: every column's key sums to the
same wrong row — 1151.9906 for 1152 at 2560×1440 — and the key steps by
exactly −0.031250417 a row instead of −1/32, so the renderer interpolates `uv.y`
with a step 1.3e-5 too steep, not per-pixel noise. Swept over the fader,
`uv.y` is off by up to 1.6e-6, 2.5e-6, 4.7e-6 and 9.0e-6 at 180, 360, 720 and
1440 rows; `uv.x` by 1e-7; the GPU by 4e-8 in both. That is inside the GL
spec's "about 1 part in 10^5", so the renderer is allowed it — and on a
vertical wipe 1e-5 of the picture height, over the picture's width, is 2.3 px
of area at 640×360. It scales with the supersampled reference's height, which
is why the 2560×1440 figure failed and the 640×360 displayed one did not, and
why 320×180 (one pixel = 1.7e-5 of the picture) passed. The check now adds
that allowance, read off the key by the co-area formula (see "Every number"),
with a negative control that every tolerance stays under a quarter-pixel shift
of its own edge. The plugin was never wrong, and nothing in `source/` changed.
CI went green on the commit that made the change (dd445f2, run 35926715895):
all nine suites of the time, and the control sweep, which the red `--area` had
kept from ever running (21 swept, 0 dead). ctest has sixteen from v0.2.1, and
CI runs them all.
(Computing `uv` from `gl_FragCoord` would dodge the interpolator, but it is
still a GL float result under the same spec clause, and a plugin change needs
a release.)

**A soft box corner is not a ramp.** Summing a linear-clip ramp over pixel
centres equals its integral exactly when the ramp's width is a whole number of
pixels (Euler–Maclaurin: the two kinks sit at the same fractional phase). A
box *corner* is `min( kx, ky )` — a 45° kink across a w×w patch — and carries
about 0.1 px of area error each. Four corners: 0.4 px, inside the tolerance. A
2×2 lattice at 16:9 has some sixty corners and read 5.3 px off. The plugin was
right; the *measurement* was the displayed area, not the continuous one.
`--area` now measures both and says which is which.

**A 45° edge has a single-phase lattice.** The pixel centres project onto a
diagonal edge's normal as a lattice of spacing 1/√2 with one phase, so the
cancellation that makes an integer width exact on an axis-aligned edge does
not happen, and the diamond read 4.5 px off for the same reason as the box
lattice. Same fix.

**Red is not the outer comparator.** With A black, B white and the border red,
green is `key ( 1 − border )` and red is `key ( 1 − border ) + border`. Their
difference is the border, exactly, and its integral is the border's width —
but red's own 50% crossing is not the outer comparator's. `--border` on the
circle recovers `outer = key + border` from the two channels first.

**The modulator's edge moves the other way from its phase.** W gets
`+m sin( 2π( f·v − φ ) )`, so the edge in x moves by `−m sin(...)`, whose
fitted phase is `π − 2πφ`. A quarter cycle of φ is −π/2 on the edge, which is
3π/2 mod 2π. The plugin was right; the harness's prediction had the sign
wrong, and the assertion against the plugin's own reduced phase is what said
which of the two to believe.

**`round` is a GLSL built-in.** A Feistel loop written `for( uint round ... )`
does not compile, and the error names neither the keyword nor the line in a
file that exists. The loop variable is `rnd`.

**The Area-law solve was 86 ms on a circle at Multiple 8×8.** Every
evaluation of the area was re-clipping a hundred lattice cells against the
picture before intersecting the disc with them. The cells do not depend on
the level; they are now clipped once per solve, and the band quadrature's
tolerance was loosened from 1e-12 to 1e-10 (a tenth of a pixel at 4K). 7.8 ms
now, and 2.8 ms for the box — still the only non-trivial cost in the plugin,
and only when Area law, both Multiples and a moving fader coincide.

Inherited from genlock and tinsel, and all bitten again on cue: the scoped
bindings clearing rather than restoring; `StoatworksAboutParams.h` needing the
SDK first; the OBJECT library; the 0..1 clamp on STANDARD defaults; the
synthetic clock; the same-second make.

**There is no `Extra Mixers`.** Until v0.1.0 the install prefix, the README,
CLAUDE.md and the release workflow all sent the bundle to
`~/Documents/Resolume Arena/Extra Mixers`, inherited from genlock's assumption
that Resolume keeps mixers in a folder of their own. It does not: genlock was
loaded by Resolume Arena 7.27.1 (Windows, 2026-09-23) out of **Extra Effects**
and offered as a layer **Blend Mode**, and the Arena binary names no other FFGL
folder. An install to Extra Mixers installs nothing Arena sees.

### Resolume's habits, found for v0.2.1

Each was a real defect in v0.2.0, and each now has a check. All of it is
proven by the harness against what Arena does, not yet watched in Arena. On
macOS, Arena 7.29 confirms the index-0 half: over REST, Opacity hidden and
Aspect Comp listed; through logging builds, the fader and a transition reach
Opacity by name. Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.

**Arena hides a mixer's index 0, so only the fader may sit there.** Arena does
not show a mixer's first parameter, on its panel or over REST, so nothing there
can be reached from Arena, REST or Companion. The fader is the one control that
may stay hidden: the layer's own fader already drives it by name. The SDK's own
mixers put their mix value there too (ffglqs's `mixVal`, the Add example's
`Opacity`). v0.2.0 had Aspect Comp at index 0, parked as harmless if never
reached, so nobody could turn it off. Arena does **not** drive index 0:
temporary builds that logged every value Arena wrote (Arena 7.29, macOS,
2026-11-29) saw v0.2.0's Aspect Comp written once at load, with its default
(1.0), and never again, while the layer's fader went 0.2, 0.85, 0.5, 1.0 and
through two 3 s SW Wipe transitions. What Arena drives is the control **named**
`Opacity`, wherever it sits. In v0.2.0, at index 4, the fader's values arrived
exactly and each transition ramped it from about 0.02 to 0.98, about 25 steps
a second, so v0.2.0's wipe did move in a transition. In v0.2.1, at index 0,
the fader's values arrived the same way and a transition ramped it 0 to 1.
**Opacity is index 0 now**, with Law beside it, because a host groups RUNS of
same-group ids; everything else keeps its order. The name stays `Opacity`, and
it is load-bearing: it is how Arena binds the layer fader and transitions to
it. Arena keys saved values by name, so a composition saved with v0.2.0 loads
with the same look. `--host` sets index 0 by index, a layout check for any host
that drives a mixer's first parameter that way (Arena does not); `--names`
pins the order by literal id; verify.sh's oxbow step reads `[ 0] Opacity`.

**The clock change-over jumped the modulator.** The epoch was taken on the
first frame, on the wall clock from zero, because Arena's unit is not voted
until four or five frames in. On the frame the host's clock took over,
`elapsed` jumped to the host's absolute time (about 88,113 s a minute after
Arena launched on the Mac, genlock's reading), and the wobble with it. **Move
the epoch when the clock changes source**: `elapsed` carries on by that
frame's own step on the new clock (a step across the two clocks means
nothing). `--clock`.

**Mod Speed was speed × elapsed.** The two agree while the slider holds still.
Turned, the product jumps by the change times the whole elapsed time: ten
minutes in at 1 Hz, one thousandth of the slider (1 → 1.004 Hz) moved the
phase 2.4 cycles, so turning the knob made the wobble leap about. The FFGL
build's phase is integrated now (`timing::Phase`: each new instant adds the
speed times the time since the last), so a repeat draw at the same time adds
nothing. The OpenFX build keeps `ModPhase( frame time, speed )`, because an
OpenFX host renders frames alone, out of order, on several threads, and a
scrubbed frame must be the played one. `--speed`.

**Never `memcmp` a padded struct for a cache key.** `Frame` is 72 bytes with
two of padding after `aspectComp`, and BeginPass builds it in ProcessOpenGL's
own stack slot, so those two bytes are whatever the host's calls left there.
The Area cache compared frames with `memcmp`, saw a different frame every time
the host's stack moved, and solved the Area law again: up to about 7 ms a frame
on tiled circles (Circle 8×8 at 1080p). `sameFrame` compares field by field,
with a `static_assert` on the size, so a new field fails the build until it is
compared. **A stack-poisoning check must scribble right before
ProcessOpenGL**, after SetTime and the harness's own GL calls: those run at the
same depth as the plugin's frame and overwrite it. Scribbled any earlier, the
GPU driver's calls happened to leave the same bytes every frame and `--cache`
passed on the old cache; on the software renderer it did not.

**The host's GL state was cleared, not restored.** Every `ffglex::Scoped*`
clears its binding to 0 on exit, and `FFGLScreenQuad::Initialise` binds and
then clears the VAO and `GL_ARRAY_BUFFER`, **so InitGL needs the guard too**,
not only ProcessOpenGL. On a host that keeps its program, textures or vertex
array bound across the call, they were gone afterwards. And the wipe replaces
what is under it: with a host's additive blend left on, the wipe was added to
the host's framebuffer; with its scissor, the picture was clipped; with front
faces culled, nothing was drawn. `HostGLState` (`GLState.h`), declared before
every Scoped\* so it is destroyed last, saves and restores the program, the
active unit, both units' textures, the vertex array and the array buffer, and
switches blending, depth, culling and scissor off while the wipe draws.
`--glstate`.

**The constructor touched the disk.** `diag::init` made the log folder (a
mkdir per level of the path) and appended the build line on the process's
first constructor. Arena 7.29 deinitialises one instance on another thread
while it instantiates the next, and deletes the SDK's prototype
mid-instantiateGL behind a slow constructor. **`diag::init` must not touch the
disk**: it only notes that logging is wanted, and the folder, the file and the
build line wait for the first line logged, InitGL's or SetHostInfo's.
`--construct` spawns a fresh process, because only the process's first
constructor shows the cost.

**Resolume draws every instant two or more times** (preview, output,
thumbnails), SetTime repeating the same time. Wipe needs no repeat guard:
the integrated phase adds nothing at a repeated time, Flip-Flop counts
arrivals at an end (a repeat at the same position is no arrival), and the Area
cache hits. verify.sh's repeat step holds a take drawn three times an instant
to the one drawn once, byte for byte. **Anything new that is stepped per call
must go on elapsed time, or take the fleet's repeat guard.**

**Flip-Flop never alternates under a transition.** A transition runs Opacity
from 0 to 1, and the jump back to 0 for the next counts as arriving at the
other end, so each transition flips twice and every one runs the same way.
Harmless, and the guide says so; Reverse sets the direction.

---

## Shape of the code

    source/Shaders.cpp      the pass. One vertex, one fragment. The waveform,
                            two comparators, the mix, and the matrix's Feistel.
    source/Pass.*           the CPU half of a frame, for both builds: host
                            values -> frame, comparators and phase -> level ->
                            the shader's uniforms. And `Shade`, the wipe
                            shader mirrored in C++ for the OpenFX build.
    source/Wipe.*           the plugin: type, parameters, the two inputs, the
                            flip-flop, the integrated modulator phase, the
                            Area-law cache.
    source/GLState.h        HostGLState: the host's GL state saved on entry,
                            put back on exit (InitGL and ProcessOpenGL).
    source/ofx/WipeOFX.cpp  the OpenFX transition: clips, params, the timeline
                            clock, pixel marshalling. No wipe arithmetic.
    source/Waveform.*       the frame, the waveform's range, the pixel-to-W
                            factor, the closed-form areas, the solver, and
                            the C++ copy of the Feistel.
    source/Controls.*       0..1 host parameters to pixels, radians, Hz.
    source/Timing.*         the host clock, the epoch (moved when the clock
                            changes source), the modulator's phase: `ModPhase`
                            for OpenFX, the integrated `Phase` for FFGL.
    source/Diag.*           a log file, for the shader that will not compile.
                            Made on the first line logged, never by the
                            constructor.
    tools/wptest/           the offline harness. Two inputs, a float FBO, and
                            the OpenFX build's shader held to the GPU (--cpu).
    tools/sweep.py          no control is silently dead.
    tools/verify.sh         all of it.

---

## Decisions taken without asking

**`Size` was dropped.** The spec listed it under the positioner. With the
level range normalised to the waveform's range over the picture (which is what
makes Opacity 1 cover the picture from any positioner), a size multiplier on
the waveform is the fader by another name in Edge law, and in Area law it
cancels out of the solve exactly. A *wipe limit* — a control that stops the
wipe short at full fader, which some desks had — would be a different control
and would have to override the Opacity-1 end stop; that is an open question
below, not a slider that does nothing.

**The positioner moves the closed patterns and the clock, not the ramps.** A
positioner on a horizontal wipe would only slide a ramp the fader already
slides, and with the range normalisation it would do nothing at all. The
hardware's positioner was for the box, circle, diamond and clock; so is this
one. The matrix ignores it too, and ignores rotation and aspect: its cells
are on the picture.

**Pixels mean pixels on the horizontal ramp.** Softness, Border Width, Border
Softness and Mod Amount are converted to waveform units through each pattern's
*reference* slope (`Derived::unitsPerPixel`: the ramp, a box's vertical side,
the diamond's axis, the circle's slope where the level is 0.5, the clock's at
a quarter-height radius) and then follow the pattern's own slope. So "16 px"
is exactly 16 on the ramp and on a box's side with Aspect Comp on, and on a
circle it is 16 at one radius and the parabola's answer everywhere else. That
is the idea, not a compromise.

**The fader is `Opacity`, not `Position`.** The spec said `Position`, and until
v0.1.0 that is what it was called, with the note that "if one session in Arena
shows it binds, renaming is a one-line change". genlock's session showed it
binds: in Resolume Arena 7.27.1 a mixer parameter named `Opacity` is driven by
the **layer's opacity fader** — genlock logged `1 → 0.42 → 1` exactly as the
layer's opacity was set — and REST writes to the mixer's own `Opacity` (0.61,
0.13) never reached the plugin. So the fader was renamed, and in Resolume the
layer's own fader drives the wipe, which is the right behaviour for a mixer.
The semantics and the maths are unchanged: 0 is A (the layer below), 1 is B
(this layer), the ends are the same bitwise branch, and Flip-Flop counts
arrivals at the layer fader's ends. The shader's uniform keeps the name
`Position`, which is what the value is to the comparator. From v0.2.1 it is
also index 0, which Arena hides (next). A transition drives it by the same
name: logging builds in Arena 7.29 on macOS saw the layer's fader and a
transition both reach `Opacity`, at index 4 in v0.2.0 and at index 0 in
v0.2.1. The picture is unwatched: REST can't show a mixer's picture.
Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.

**Index 0 is the fader, `Opacity` (v0.2.1).** Arena does not expose a mixer's
first parameter — measured on genlock, whose Key Source (id 0) was absent from
Arena's mixer panel and REST JSON, and on Wipe (below). Wipe was built with
`Pattern` at index 0, which in Resolume would have left every wipe a
horizontal one, so v0.1.0 put `Aspect Comp` there, on, as the control whose
default is right if nobody can ever change it. Arena left it alone (a logging
build in Arena 7.29 on macOS saw it written once at load and never again), but
nobody could turn it off. The fader is the one control that may stay hidden,
because Arena drives it by name, so v0.2.1 moves the Fader group (Opacity,
Law) to ids 0-1; every other control keeps its relative order, now from id 2.
Renumbering is harmless for saved work, because Arena keys saved values by
name. `wptest --names` pins the order by literal id, `--host` sets index 0 by
index (a layout check, not something Arena does), and `verify.sh`'s oxbow step
asserts `[ 0] Opacity`. Arena 7.29 on macOS hides index 0, lists the other 25
from Law, and drives `Opacity` there from the layer's fader and a transition
(Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there). Aspect Comp is now reachable in Resolume (listed on macOS,
and it reads back what REST sets), so the ellipse is a setting there too.

**Reverse mirrors W within its range**, `wMin + wMax − W`, rather than
swapping A and B: a reversed box *closes* on A rather than opening on B, and a
reversed ramp runs from the other side, which is what the switch did.

**Flip-Flop counts arrivals.** A transition is an arrival at one end from the
other; the first arrival after the plugin is created counts for nothing,
because a transition that never started cannot complete. Turning Flip-Flop
off clears the state.

**The matrix's order is a Feistel permutation**, so the ranks are exactly the
integers 0..N−1 once each, the area below any level is exactly a count, and
the same integer arithmetic runs on the CPU and the GPU. A hash would have
been simpler and would have made "the B area is the fader" false by a random
few percent on every matrix.

**Area law integrates the soft band.** Solving for the *hard* area and then
softening it would leave the visible area off by area″·softW²/12 — tens of
pixels on a box at a soft setting — because a soft box's mixed region is not
symmetric about its edge. The solve uses the mean of the hard area over the
comparator's band, which is exactly the integral of the key. Adaptive
Simpson, because the hard area has kinks where a shape's corner reaches the
picture's edge.

**The modulator runs down the picture** for every pattern but the vertical
wipe, where it runs across, because a sine added to a vertical wipe's own
coordinate does not wobble its edge, it only shifts it.

**No presets.** Twenty-one controls in five groups did not seem to need one,
and the preset machinery is the fleet's largest source of host-behaviour
assumptions. It can be added later without moving anything. **No Arena
presets in v0.2.1 either**, where the fleet's effects gain them: the preset kit
(`~/Projects/infrastructure/stoatworks-backend/resolume-presets`) cannot yet
list or check a mixer's presets in Arena, so this release ships none.

---

## What genlock measured in Arena

genlock v0.1.0 was set as a layer's Blend Mode in **Resolume Arena 7.27.1**
(build 15990) on win-lab — Windows x64, Mesa llvmpipe, no GPU — through Arena's
REST API on 2026-09-23, and its own log read back. What that established about
*any* FFGL mixer, and what Wipe changed because of it:

| Measured on genlock | What Wipe does about it |
|---|---|
| Mixers load from **Extra Effects**; there is no Extra Mixers | Install path, README, CLAUDE, CMake and the release workflow now say Extra Effects |
| Registered as category 2 and chosen in a layer's **Blend Mode** list (the same list serves transitions) | The docs say how to pick it |
| Both inputs arrive **padded** (1280×720 of 1280×768) | Nothing: one MaxUV per input was already the design, and `--mixer` checks it |
| `SetTime` **every frame, in milliseconds**; `SetBeatInfo` every frame | Nothing: the clock already votes its unit; `--pipe` drives milliseconds like Arena |
| A parameter named **`Opacity` is bound to the layer's opacity fader**; REST writes to the mixer's own are overridden | The fader was renamed `Position` → `Opacity` |
| **The mixer's first parameter is not exposed** (genlock's Key Source, id 0) | v0.1.0: `Aspect Comp`, default on, moved to index 0, where nobody could reach it. v0.2.1: `Opacity`, the one control that may stay hidden |
| No one-input call observed while the layer below was cleared and refilled | The guards stay; not proven never |
| No mixer frame can be grabbed over REST | Nothing claims a picture inside Resolume |

Wipe's own session, below, re-checked the Extra Effects, Blend Mode, `Opacity`
and first-parameter rows on Wipe itself. The padding and clock rows have not
been re-run with Wipe.

---

## What Wipe showed in Arena

A CI build of v0.1.0 in **Resolume Arena 7.27.1** (build 15990) on win-lab —
Windows x64, Mesa llvmpipe, no GPU — on 2026-09-23. The fleet's Arena gate
cannot gate a mixer, so it was probed by hand over Arena's REST API and read
back from the plugin's own diag log, as genlock was.

- **Loads from Extra Effects.** Arena's log registers it as
  `'SW Wipe' uid: WP01 category: 2`, beside Resolume's own blend modes, and it
  is offered in every layer's Blend Mode list.
- **Initialises.** Set as layer 3's blend mode over a still on layer 2, the
  diag log shows `initialised` on `Mesa llvmpipe ... 4.5 (Core Profile)` and
  `host=Resolume Arena version=7.27.1 15990 loaded from C:\Users\lab\Documents\Resolume Arena\Extra Effects\Wipe.dll`.
  No error lines in either log.
- **The layer's opacity drives `Opacity`.** Setting the layer's opacity to 0.3,
  0.7 and 1.0 read back as the mixer's `Opacity` 0.3, 0.7 and 1.0; a REST write
  of 0.2 to the mixer's own `Opacity` was overridden (read back 1.0, the
  layer's). As designed.
- **Other parameters take REST writes.** Pattern = Circle took.
- **Index 0 is hidden, and it was Aspect Comp.** The mixer panel exposes 25 of
  the 26 declared parameters; the missing one is Aspect Comp, id 0. Second
  mixer to show Arena hiding a mixer's first parameter, after genlock. Hiding
  Aspect Comp there was what v0.1.0 planned, but it left nobody able to turn
  it off: v0.2.1 puts Opacity there (see "Decisions").
- **Not established:** no frame of the mixer's output was captured (Arena's
  REST does not serve a mixer's picture), so a correct render in Resolume is
  not claimed. A transition wasn't checked in this session (it was later, on
  the Mac: next), and whether Arena ever calls a mixer with one input remains
  open.

**v0.2.1 in Arena 7.29 on macOS, through its REST API and logging builds:**
SW Wipe is listed among the layer blend modes, and selecting it lists 25
controls, starting with Law. Opacity (index 0) is hidden, as Arena hides a
mixer's first parameter. Aspect Comp is listed and reachable. Pattern and
Aspect Comp take the values set and read them back. Temporary builds that
logged every value Arena wrote (2026-11-29) showed the layer's opacity fader
and a 3 s SW Wipe transition both reaching Opacity; in v0.2.0 the same reached
Opacity at index 4, while Aspect Comp at index 0 was written once at load and
never again. **Not checked:** the picture. Nobody has watched it, and REST
can't serve a mixer's picture. On Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.
Beyond that, what has run is the harness and verify.sh: `oxbow probe` reads SW Wipe, WP01,
a MIXER with two inputs, parameter 0 Opacity, and ofxprobe loads the OpenFX
bundle with the Transition and General contexts and renders it (below).

---

## What is genuinely verified, and what is assumed

**Verified, by measurement, on this machine (Apple M4 Max, macOS 26.4.1),
2026-09-23**, at 640×360 and 320×180 unless stated — the numbers are in the
table above and in the README's Status. In one line each: two inputs at two
sizes with two MaxUVs resolve independently (0 sentinel pixels, 0.000 of 255,
the marker within one source texel); the five guards hold; Opacity 0 is A
and 1 is B bitwise on all seven patterns with everything on; a hard edge lands
on its column with 0 pixels wrong and a soft one integrates to 0.0000 px; the
circle is round to 0.0011 px and the ellipse has the picture's aspect to four
figures; every pattern's area is the fader to within 0.33 px continuous (0.68
displayed, corner-free); the horizontal soft edge is 12.8000 of 12.8 px and
the circle's follows the parabola to 0.001 px at three radii; the border is 12
columns exactly, integrates to 12.0000 px, and follows the parabola on the
circle; the modulator is a 16.0000 px sine with 0.0000 px residual whose phase
advances as the clock says; Flip-Flop alternates bitwise; all 21 controls
change the picture; the build is universal, exports `plugMain`, ad-hoc signs
and probes as `SW Wipe / WP01 / mixer / inputs 2..2`.

**Added for v0.2.1, same machine, `tools/verify.sh` green:** the 16 suites
(ctest has all 16, and CI runs ctest), 13 of them again on Apple's software
renderer, the repeat step, and the oxbow step now reading parameter 0 as
**Opacity**. Index 0 set by index is the wipe at that position, bitwise; the
clock joins Arena's milliseconds with no jump; Mod Speed turned ten minutes in
moves the phase by one frame's worth; a dirty host's GL state comes back
whole, with the same picture; the first constructor takes under 1 ms and
makes no folder; the Area law solves once over nine identical frames; and a
take drawn three times an instant is the one drawn once, byte for byte. The
openfx step passes in ofxprobe: it loads with the Transition and General
contexts, renders a Transition half-way, Transition 0, 0.5 and 1 are three
different pictures, and the General context with no frame rate runs the
modulator at 24 fps.

**The render cost**, `wptest --bench`, 120 frames after a 20-frame warm-up,
`glFinish` both sides, the matrix pattern with softness, border and
modulation on (the most arithmetic per pixel):

| | ms/frame, worst of three runs | % of a 60fps frame |
| --- | --- | --- |
| 1280×720 | 0.021 (0.032 in a verify run) | 0.1–0.2% |
| 1920×1080 | 0.035 (0.038) | 0.2% |
| 2560×1440 | 0.052 (0.055) | 0.3% |
| 3840×2160 | 0.107 (0.117) | 0.7% |

As genlock found, a tenth of a millisecond is close to what a `glFinish`
round trip costs to observe; take the ceiling, not the mean. The Area-law
solve, on the CPU, per frame in which something changed: under 0.06 ms for
any single pattern, 2.8 ms for a box at Multiple 8×8 and 7.8 ms for a circle on
a quiet machine — 6.9 and 16.9 ms in a verify run taken while seven other
plugin builds were loading the CPU. Take the ceiling. Until v0.2.1 a host
could pay that every frame, not only on a change: the cache compared padding
bytes the host's stack had left (see the trap "Never `memcmp` a padded
struct").

**Assumed, or not yet done:**

- **On macOS, only Arena 7.29's REST listing and logging builds (v0.2.1).** On Windows v0.1.0 was
  probed by hand in Arena 7.27.1 (above): loading, Blend Mode, the `Opacity`
  binding and the hidden index 0 are measured on Wipe. Still inferred from
  genlock only: that both inputs arrive padded and that the modulator travels
  on Arena's millisecond clock. No mixer's picture has been looked at inside
  Resolume.
- **v0.2.1 in Arena: listed and driven, never watched.** On macOS Arena 7.29
  lists it as a blend mode with Opacity hidden and 25 controls from Law, and
  Pattern and Aspect Comp read back what REST sets; logging builds saw the
  layer's fader and a transition reach Opacity. The integrated Mod Speed, the
  clock rebase, the Area cache, `HostGLState` and the quiet constructor are
  proven by the harness against what Arena does, not watched in it, and nobody
  has watched the wipe the fader or a transition makes. Windows: Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there.
- **The checks have held on one other rasteriser only.** The tolerances are
  derived and the "would this hold" list above is argued. On CI's GPU-less
  macOS runner every suite passes, once `--area` allowed for the GL spec's
  1 part in 10^5 (see the trap "The software renderer's `uv` is good to
  1 part in 10^5");
  the harness has never run on llvmpipe. The Windows DLL compiles with MSVC in
  CI, and ran in Arena only for the probe above.
- **Premultiplied alpha is assumed.** `mix( a, b, key )` on whatever the host
  hands over; the border is composited opaque.
- **The spec's `Size` is not here**, for the reason above.
- **Area law with modulation on** is the area of the unmodulated waveform;
  the sine's mean over a non-integer number of periods is not accounted for.
- **The OpenFX build has been in one real host**, Resolve 21.1's Edit page,
  as a transition (see "The OpenFX build"). It is held to the FFGL plugin pixel
  for pixel (`--cpu`) and was rendered through a test host's Transition
  context; Resolve's Fusion page is checked only through that host's Fusion
  quirks, and Vegas, Nuke and Natron not at all. The browser demo came later
  too; see *The browser demo* below.

---

## Open questions

1. ~~Does Resolume bind `Opacity`?~~ **Yes, answered on genlock and then on
   Wipe itself** (2026-09-23): the layer's opacity 0.3/0.7/1.0 read back as
   Wipe's `Opacity`, and a write to the mixer's own was overridden. A
   transition drives it too, by name: at index 4 in v0.2.0 and at index 0 in
   v0.2.1 (logging builds, Arena 7.29 on macOS, 2026-11-29; Windows
   Arena 7.27.1 on win-lab, on Mesa's llvmpipe, lists SW Wipe as a blend mode with all 25 controls, Law first, Opacity hidden and Aspect Comp reachable, and Pattern and Aspect Comp take values; nobody has watched the picture it makes there). Still open: the picture a transition makes, which nobody
   has watched, and whether the autopilot moves it.
2. **Should there be a wipe limit?** A control that stops the wipe short at
   full fader — a split-screen or a spotlight — is what `Size` would have
   been if it overrode the Opacity-1 end stop. It would break `--ends` for
   that setting on purpose.
3. **Should softness be a fraction of the picture rather than pixels?** The
   hardware's softness was a fraction of the line time. Pixels is what the
   spec asked for, and it means a 4K edge is half the width of a 1080p one.
4. ~~Does a mixer get `SetTime`?~~ **Yes, answered on genlock**: every frame,
   in milliseconds since Arena started. `timing::Clock` votes the unit and
   works frame-relative, so `Mod Speed` should travel in Resolume; not yet
   seen on Wipe. From v0.2.1 `--clock` drives the vote from Arena's measured
   offset, and the switch to the host's clock no longer jumps the phase.
5. **Is the Area-law solve fast enough on a slow CPU at Multiple 8×8?** 7.8 ms
   here on the render thread; a table per (pattern, multiples) would remove
   it, at the cost of the closed form.
6. **Does Arena ever call a mixer with one input?** Not seen on genlock or on
   Wipe; the guards stay.
7. ~~Why does `--area` fail on the GPU-less runner at 640×360?~~ **Answered:
   the test was wrong, not the plugin.** Apple's software renderer interpolates
   `uv.y` up to 9e-6 off (the GPU: 4e-8), inside the GL spec's 1 part in 10^5,
   and the check had no room for it. See the trap "The software renderer's
   `uv` is good to 1 part in 10^5".

---

## The browser demo

**<https://wipe-demo.stoatworks-labs.com>**, served from `demo/` by this repo's
own Worker (`wrangler.toml`). Built 2026-09-24 on the shared kit
(`stoatworks-backend/resolume-demo`, vendored into `demo/vendor/`), the first
**mixer** in the suite.

**What runs for real.** The plugin's two shaders, `kVertexShader` and
`kWipeShader`, copied into `demo/plugin.js` unedited and compiled by the kit's
`port()` (the version line and precision qualifiers, nothing else) into
WebGL2. `demo/tools/check_shaders.py` compares them with `source/Shaders.cpp`
character for character and `tools/verify.sh` runs it; one changed character in
the comparator fails it (run 2026-09-24). The one escape is the backtick around
`soft` in a comment, which the checker decodes; any other backslash is refused.

**What is a port, checked by nobody but a reader.** `demo/waveform.js` is
Controls.cpp (every `...FromParam`, float32-rounded as the plugin's floats are),
Waveform.cpp (`Derive`, `EdgeLevel`, and the whole Area law: half-plane,
polygon, disc and wedge clipping, the lattice preparation, the adaptive Simpson
band integral and the 60-step bisection) and Timing.cpp's `ModPhase` and,
from v0.2.1, `Phase`. `demo/plugin.js` carries `ProcessOpenGL`'s Flip-Flop
state machine, integrated modulator phase and area cache and sets every
uniform the plugin sets. A self-consistency run of the port
in Node (every pattern, 1×1 / 3×2 / 8×8, softness 0 / 32 / 64 px, both
directions) puts `SoftArea(AreaLevel(p))` within 6e-11 of p, except the hard
matrix, which is quantised to one cell of 576 as the C++ is. That is the port
agreeing with itself, not with the C++: no C++-vs-JS comparison exists.
`MatrixRank` is not ported — the Feistel order runs in the shader only, as in
the plugin.

**Decisions taken without asking:**

- **Two inputs from one kit.** The kit hands a demo one input. A (the layer
  below, `inputTextures[0]`) is the kit's clip, relabelled `Clip A`, and the only
  one "Use my own…" replaces. B (this layer) is a second `SourceRenderer` from the
  kit's own `sources.js`, at the same raster and on the same clock, picked by
  the kit's one extra transport dropdown (`demo.variants`, labelled `Clip B`).
  That dropdown exists for "which bundle"; Wipe ships one bundle, and B is
  transport, not a parameter the plugin declares, so it must not be in the
  inspector. Defaults: A colour bars, B the geometry card. Done in the page, not
  the kit, because this is the first mixer; a second one is the moment to teach
  the kit two inputs.
- **Opacity is a slider**, first, in the Fader group, where the plugin declares
  it from v0.2.1. In Arena it is the mixer's hidden index 0, driven by the
  layer's opacity fader or a transition, and the mixer's own control is not
  shown; the hint and the disclosure say so. There is no auto-fader —
  Resolume's transitions are the host's, not the plugin's.
- **Opacity is shown**, although Arena hides a mixer's parameter 0: a browser
  does not, and hiding it would be inventing a host behaviour. (Until v0.2.1
  this was Aspect Comp's entry.)
- **Multiple H / V are dropdowns** of 1..8 (FF_TYPE_INTEGER; the kit has no
  integer control — galvo's answer).
- **Both MaxUVs are 1**: the page's textures are unpadded, so the per-input
  MaxUV the `--mixer` check exists for has nothing to correct here. Disclosed.
  A visitor's own file does arrive at its own size, so the two HalfTexel clamps
  then differ, as they do in Resolume.
- **The lattice Area solve runs in a worker** (`demo/area-worker.js`). A
  Box/Diamond/Circle with a Multiple above 1 and the soft edge up costs the port
  0.6 to 2.4 s a solve in Node on this Mac, and a solve per slider event froze
  the page. The plugin blocks its render thread; the page draws with the last
  level it has until the answer lands, and the stats line says "solving".
  Everything else solves in line and caches on the same inputs as the plugin.
  (How fast the C++ is at 8×8 with softness is its `--bench`'s business; the
  page makes no claim about it.)
- **A statistics line under the picture** reports the level the plugin's code
  chose and the B area read back out of the plugin's own `SoftArea` at that
  level — so Edge law visibly gives an area that is not the fader and Area law
  one that is. The plugin draws no such thing; the disclosure says so.
- **The clock** is the page's, in seconds, and from v0.2.1 the modulator's
  phase is integrated over it by the port of `Phase`, as the plugin integrates
  it, so turning Mod Speed changes the rate, not the phase. Restart sends the
  page's clock back to 0, which Resolume's never does, so the page starts the
  phase over there, as a fresh instance would. The plugin's unit detection
  (Resolume sends milliseconds), frame-relative epoch and its rebase at the
  clock switch are host plumbing and are not exercised.
- **Absent:** the About block (a web page has links of its own). Wipe has no
  audio path, so nothing is missing for want of one.
- **Presets** are only combinations of the plugin's own parameters.

**Verified 2026-09-24** headlessly (Chrome + SwiftShader through
`stoatworks-backend/release/cdpshot.py`'s Chrome class): no console errors or
warnings; Pattern Horizontal → Circle changes the canvas by a mean 40 levels
against 0.05 for motion alone; Edge law's circle at fader 0.5 reports 74.05 %
B and Area law 50.00 %; Flip-Flop counts transitions and the reversed box
reads 30 % B at a 30 % fader where the forward one reads 16 %. Deploy with
`cf-run npx wrangler deploy` from the repo root, or push to main:
`.github/workflows/deploy.yml` (idler's, added the same day) deploys `demo/`
and checks the live `<head>` is this build.

---

## The OpenFX build

Added 2026-10-03: `source/ofx/WipeOFX.cpp`, `Wipe.ofx.bundle`, the fleet's
first OpenFX **Transition**. The fleet's other 22 ports are filters or
generators; this is the first two-input one.

**The mapping.** The FFGL build's input 0 is A, the layer below, shown whole at
Opacity 0; input 1 is B, this layer, shown whole at Opacity 1. OpenFX's
Transition context has the same shape: **SourceFrom** is A, shown whole at
Transition 0; **SourceTo** is B, at 1; the spec-mandated `Transition` param
(`kOfxImageEffectTransitionParamName`) is Opacity. So a timeline transition
starts on the outgoing clip, and a Pattern opens the same way in both builds.
`isIdentity` passes SourceFrom through at Transition ≤ 0 and SourceTo at ≥ 1 —
the FFGL ends branch, done by the host — and the render branches at the ends
as well, copying the input without a premultiply round trip, for a host that
never asks.

**What is shared, and what is mirrored.** `Pass.cpp` is the top of what was
`ProcessOpenGL`: HostValues (the 0..1 controls, whose defaults both builds now
declare from one place) → `BeginPass` (frame, comparators in W units,
modulator phase) → `LevelFor` (Edge, or the Area solve) → `UniformsFor` (the
floats the shader receives). The FFGL plugin calls it; its output did not move
— eight distinct renders through `wptest --out` were byte-identical before and
after the extraction (2026-10-03), and every suite still passes. `Shade` is
the wipe shader's `main`, `waveform`, `cper`, `matrixRank` and `compare` in
C++ float (`//= mirrored`; the matrix's Feistel is the existing `MatrixRank`);
`wptest --cpu` holds it to the GLSL. WipeOFX.cpp contains no wipe arithmetic:
OFX pixel formats in and out (8/16-bit and float, RGB and RGBA, straight alpha
premultiplied on the way in and back out), the timeline clock, and a
multi-threaded `OFX::ImageProcessor`.

**Decisions taken without asking:**

- **Transition AND General.** General has the same two clips and makes
  `Transition` an ordinary keyframeable control; it is the only way Nuke,
  Natron or Fusion, which host no Transition context, can use a two-input
  effect. It costs no code, and Resolve's own transition sample
  (`DissolveTransitionPlugin`, in Resolve's Developer/OpenFX folder) declares
  the same pair. (That sample's CPU path also swaps From and To once where its
  GPU path swaps them twice; this build follows the spec, and in Resolve 21.1
  the spec's order is what arrives -- see "In DaVinci Resolve" below.) General
  is also what makes Wipe a Fusion tool, which is where the frame-rate trap
  below came from.
- **No Flip-Flop.** It counts arrivals at the fader's ends — state carried
  from frame to frame, which an OpenFX render may not have (frames come
  alone, out of order, on several threads) — and a timeline transition is its
  own instance with no previous transition to remember. Reverse, which
  Flip-Flop only ever toggled, stays. The description and Reverse's hint say
  why; the hint also says it is not a host's own reverse.
- **The modulator's phase is `seconds × Mod Speed`**, seconds being the
  frame's time over the frame rate -- the output clip's, else either input's,
  else the effect's, each read caught, else **24**, Resolve's default timeline
  rate (`framesPerSecond`). The FFGL phase runs from the first frame drawn,
  and from v0.2.1 is integrated over the host's time (`timing::Phase`), so
  turning Mod Speed live changes the rate and not the phase. A frame rendered
  alone cannot be integrated, so this build keeps the product, and a scrubbed
  frame is the played one.
  Frame N rendered alone, after 0..N−1, and after later frames is
  byte-identical.
- **The Area law is solved every render**, never cached: a cache is mutable
  state across renders. Under 0.1 ms for a single pattern; ~7.5 ms for a
  Circle at Multiple 8×8 with the soft edge up, the worst there is.
- **Inputs are read pixel for pixel** in the host's coordinates; outside an
  input's bounds is transparent black, as OpenFX says. The FFGL build stretches
  each layer over the output (two MaxUVs) because Resolume hands a mixer two
  layers of any size; an OpenFX host conforms a transition's clips first, and
  at matching sizes the two readings are the same texel.
- **Pixel sizes follow the render scale** (Softness, Border Width, Border
  Softness and Mod Amount are pixels of the full-size output) **and Aspect
  Comp folds in the pixel aspect** — `Frame::pixelAspect`, which the FFGL
  build leaves at 1, where Derive is bit-for-bit what it was. Resolume has
  neither, so the demo's port of Derive does not need it.
- **Parameter names** are the FFGL labels in camelCase (`pattern`, `law`,
  `softness`, `borderWidth`, `borderSoftness`, `borderColour`, `centreX`,
  `centreY`, `rotation`, `aspect`, `modAmount`, `modFrequency`, `modSpeed`,
  `multipleH`, `multipleV`, `aspectComp`, `reverse`) plus the mandated
  `Transition`. They are permanent: saved projects name them. The border
  colour is one RGB param where FFGL declares three. Groups and order are the
  FFGL build's as they were until v0.2.0, **Pattern first**: from v0.2.1 the
  FFGL build puts the Fader group first because Arena hides a mixer's index
  0, and no OpenFX host does anything of the kind, so this build keeps its
  order (`Transition` is in the Fader group, after Pattern). Aspect Comp is
  visible. Tiles are declined: the waveform and the Area level belong to the
  whole picture.

**Verified (2026-10-03, Apple M4 Max, macOS 26.4.1):**

- `wptest --cpu`: see the table above. Zero failures on the GPU and on the
  software renderer.
- **Through a host.** A test build of the fleet's ofxprobe that hosts the
  Transition context (scratch, not yet in resolume-ofx-bridge) rendered
  `Wipe.ofx` from the harness's own two cards at 640×360, against the FFGL
  plugin's GPU render (`wptest --out`, 8-bit): 18 renders over eight settings
  (defaults; Circle, Area law, soft, red border; Box 3×2 rotated off-centre;
  Clock ×2 modulated at 0.2 s; Matrix soft with border; Diamond reversed, Area
  law, Aspect Comp off; Vertical ×3 modulated; the two ends) — **52 of
  4,147,200 pixels differ, worst 1/255**, and the same in float depth.
  Transition 0 and 1 are the two cards **bitwise**, whether rendered or passed
  through by isIdentity (which the host reported taking). A Box against the
  FFGL Circle differs on 68,212 px. Determinism: frame 7 alone = after 0–6 =
  after 20 and 3. The 1 Hz modulator repeats every 25 frames at 25 fps.
- **Cost** through that host, 1920×1080 8-bit RGBA, its 8 threads, median of
  nine: 2.8 ms (Horizontal, hard), 3.2 ms (Circle, soft), 6.4 ms (Matrix with
  softness, border and modulator — the most per pixel), 7.8 ms (Circle 8×8,
  Area law — the serial solve). One thread (`wptest --cpu-bench`): 23–47 ms.
- `tools/verify.sh`: the bundle is universal, exports `OfxGetPlugin`, its
  plist names the binary on disk and it ad-hoc signs; ofxprobe loads it as
  `com.stoatworks.wipe` with the Transition and General contexts.
  `-DWIPE_BUILD_FFGL=OFF` configures and builds with no FFGL SDK and no GLEW;
  the OFX sources are warning-free under `-Wall -Wextra`.

**The traps:**

- **A host property that is missing must never escape a render.** The Support
  library's getters throw when a host lacks a property, and an exception out of
  `render` is a failed frame. Resolve's Fusion page has no frame rate on its
  clips, only on the effect, and the first build -- whose clip fps read was
  guarded against zero but not against absence -- failed every Fusion render
  while working on the Edit page. Every clip-property read in WipeOFX.cpp is
  now inside a catch with a stated default.
- **Apple's software renderer's `sin` is 1.1e-3 off** over the modulator's
  arguments (the GPU's: 1.1e-7). GLSL sets no precision for sin at all, so a
  hard, modulated edge lands 12–16 pixels differently there than on the GPU —
  in the FFGL plugin itself, nothing to do with the port. `--cpu` measures the
  renderer's sin rather than assuming a bound.
- **The software renderer's `uv` moves the texture fetches too.** 9e-6 off a
  texel centre blends a quarter of a percent of the next texel in, which at
  a card's own hard edge is ~2/1000. The `--cpu` allowance reads the cards
  bilinearly at its corners for that reason.
- **The same-second make trap bit the mutation test.** Restoring Pass.cpp
  within the second the mutant was compiled left the mutant's object in the
  dev build, and `--cpu` there failed 143k pixels on the soft settings — a
  second, accidental mutation test, and the reason the numbers above come
  from a clean universal build.

**In DaVinci Resolve** (Studio 21.1, macOS, through OFX_PLUGIN_PATH; the
lead, 2026-10-03):

- **Edit page, as a transition: works.** Added with
  `TimelineItem.AddTransition`, category "ofx". The frames before the
  transition are exactly SourceFrom and the frames after it exactly SourceTo,
  so the spec's order is the order Resolve feeds. Progress is linear across
  24 frames, and Resolve sends **Transition ≈ (n + 0.5)/24** -- the middle of
  each frame, never exactly 0 or 1 -- so inside a Resolve transition
  `isIdentity` never fires and every frame is rendered. Re-confirmed by the
  lead with the Fusion fix below in (35dea77): the same clip order, linear
  progress, and the exact clips outside the transition.
- **Fusion page, as a tool (the General context): the first build FAILED.**
  Resolve's Fusion page provides no frame rate on its clips (SourceFrom,
  SourceTo, Output) and leaves out their Unmapped pair and the two
  render-status properties; the effect does carry a frame rate, which follows
  the timeline (24 in a 24 fps project, 25 in a 25 fps one; a property dump,
  2026-10-04). The first build read a clip's: the Support library threw
  `PropertyUnknownToHost: OfxImageEffectPropFrameRate` out of `render` as
  kOfxStatErrMissingHostFeature, and Fusion reported that the composition
  "could not be processed". **Fixed:** `framesPerSecond()` catches every read,
  so in Fusion it reaches the effect's rate, and falls back to 24 only where
  neither a clip nor the effect reports one; `isConnected`, the
  premultiplication and the components are read inside a catch too. Nothing
  here reads FrameRange, the Unmapped pair or the render statuses, and no
  temporal fetch exists to clamp. **Checked under the test host's
  `--quirks fusion`**, which is stricter than Fusion: it removes the frame rate
  from the effect as well as every clip, sets clip FrameRange to [0, 0] and
  drops the Unmapped pair and the render statuses (2026-10-04). The first build
  (cc39f44) fails there, General context and Transition context alike, with
  `kOfxStatErrMissingHostFeature` -- the failure Fusion showed -- and this one
  renders. The probe feeds Wipe's two named clips only in the Transition
  context, so the picture is compared there: under the quirk, Vertical ×3
  modulated at frame 5 is **byte-identical** to the same render from a host
  reporting 24 fps and differs from 25 fps; in the General context (inputs
  unconnected) the quirk render is byte-identical to the 24 fps one too. Every
  normal-host result above is unchanged to the hash. verify.sh runs the quirk
  renders when OFXPROBE has `--quirks`. **Not yet re-run in Fusion itself.**

**Not verified:** Vegas, Nuke, Natron. How Resolve's own transition controls
(ratio, reverse, ease) reach `Transition` beyond the default linear one. The
Windows build is compiled by CI and has not rendered a frame; the Linux build
is compiled on AlmaLinux 8 and load-tested on Rocky 8 by CI, and has not
rendered a frame. 16-bit output and RGB-only clips are written and
unexercised (the test host delivers 8-bit and float RGBA).

### Declare the output frame-varying, or Fusion repeats a generator's first frame

`getClipPreferences` calls `setOutputFrameVarying( true )`. Mod Speed moves the
pattern's edge with the frame's time. Without that declaration a host may treat the
output as fixed while the inputs and parameters hold still. Measured 2026-10-04 in
Resolve Studio 21.1's Fusion page: every fleet generator rendered frames 20-22
byte-identical, none having declared it, and with the declaration they animate.

A tool fed by a MediaIn is re-rendered every frame either way, so in Fusion this
changes nothing visible; the declaration is still the correct one, and other hosts
(Nuke, Natron) cache by it.

The flag changes no pixels: `ofxprobe` renders byte-identical with and without it,
on a moving sequence, on a still and under `--quirks fusion`.

---

## Notes

Cross-cutting fleet knowledge lives in
[fleet-notes](https://github.com/stoatworks-labs/fleet-notes). The mixer
account is genlock's, and belongs there.
