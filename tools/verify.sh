#!/usr/bin/env bash
#
# Everything, in the order that fails fastest.
#
# Each check answers a question none of the others can:
#
#   shaders       does the shader compile, through a real GLSL compiler,
#                 before a host has to find out. A shader that will not
#                 compile presents to an operator as "the mixer does
#                 nothing", with the real message buried in the log.
#   demo          the browser demo's copy of both shaders is still the
#                 plugin's, character for character
#   build         a fresh universal Release build, which is what ships
#   suites        the plugin's claims, measured at TWO rasters: two inputs
#                 at two sizes with two MaxUVs, the fader's ends bitwise on
#                 every pattern, the edge where Edge law puts it, the B
#                 area where Area law puts it, the soft edge and the border
#                 following the waveform's slope, the modulator's sine, and
#                 the flip-flop; index 0, set by index, is the fader (--host,
#                 a layout check); and the host's habits: its clock
#                 undeclared and in ms (--clock),
#                 Mod Speed turned while it runs (--speed), a dirty GL context
#                 (--glstate), a constructor on a deadline (--construct), and
#                 the Area law's cache (--cache)
#   repeat        a moving take drawn once and three times per host instant,
#                 as Resolume draws preview, output and thumbnails: the same
#                 bytes, or something is stepped per call
#   cpu           (one of the suites) the OpenFX build's C++ copy of the
#                 wipe shader, Pass.cpp's Shade, against the GLSL pixel for
#                 pixel: the mirror cannot drift without failing here
#   software      the same suites on Apple's software renderer, which is
#                 what a GPU-less CI runner gets: a check calibrated on this
#                 Mac's GPU fails here before it fails in CI
#   sweep         does every control change the picture
#   registration  does the bundle contain a plugin at all -- a file-scope
#                 CFFGLPluginInfo nothing names, which a linker may drop
#                 while still producing a bundle that loads and exports
#                 plugMain
#   lipo          is the macOS build really universal, or did CMake latch
#                 the architecture list before -DCMAKE_OSX_ARCHITECTURES
#                 arrived and report success anyway
#   plist         does CFBundleExecutable name the binary that is actually
#                 on disk -- if it does not, codesign reports "code object
#                 is not signed at all" about a *nested* object and mentions
#                 neither the plist nor the cause
#   codesign      the exact command the release job runs, against a copy
#   oxbow         the name, id and TYPE a host sees. This one earns its
#                 place here more than anywhere else in the fleet: the
#                 only thing that makes this a mixer rather than an effect
#                 is the eighth argument of a macro, nothing in the build
#                 would notice if it were wrong, and a mixer that
#                 registered as an effect would be handed one input and
#                 return FF_FAIL for ever.
#   openfx        the OpenFX bundle: universal, exports OfxGetPlugin, its
#                 plist names the binary on disk and it ad-hoc signs (the
#                 release job's command), and a host loads it and sees a
#                 Transition -- and renders one, given a probe that can host
#                 the Transition context, and renders in the General context
#                 without a frame rate, given one with --quirks fusion
#   bench         the render cost, for the record. Not pass/fail -- there is
#                 no threshold worth asserting on somebody else's GPU -- but
#                 a verify run leaves a timing on the record, which is what
#                 turns "it feels slower" into a comparison.
#
# The last five are release-job work done locally on purpose. A check that
# only runs in CI, after a tag, is a check that will catch you after the tag.
#
set -uo pipefail

cd "$(dirname "$0")/.."

# resolume-ofx-bridge, for ofxprobe. It sits beside this repo's checkout --
# and from a git worktree `..` is the worktrees folder, not Projects/resolume,
# so the main checkout is found through git's common dir as well.
# WIPE_BRIDGE overrides both, and OFXPROBE the probe itself.
BRIDGE="${WIPE_BRIDGE:-}"
if [ -z "$BRIDGE" ]; then
	for candidate in "../resolume-ofx-bridge" \
	                 "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")/../resolume-ofx-bridge"; do
		if [ -d "$candidate/build" ]; then
			BRIDGE="$candidate"
			break
		fi
	done
fi
BRIDGE="${BRIDGE:-../resolume-ofx-bridge}"

# oxbow, the FFGL test host. It sits beside this repo's checkout -- and from
# a git worktree `..` is the worktrees folder, not Projects/resolume, so the
# main checkout is found through git's common dir as well. OXBOW names the
# binary outright.
OXBOW_REPO=""
for candidate in "../oxbow" \
                 "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")/../oxbow"; do
	if [ -d "$candidate/build" ]; then
		OXBOW_REPO="$candidate"
		break
	fi
done
OXBOW_REPO="${OXBOW_REPO:-../oxbow}"

BUILD="${BUILD:-build-universal}"
failures=0

step() { printf '\n\033[1m== %s\033[0m\n' "$1"; }
pass() { printf '   \033[32mok\033[0m   %s\n' "$1"; }
fail() { printf '   \033[31mFAIL\033[0m %s\n' "$1"; failures=$(( failures + 1 )); }

#---------------------------------------------------------------------------
# The shader, through a real GLSL compiler.
#
# --target-env=opengl4.5 with -fauto-map-locations: glslc targets SPIR-V,
# which demands an explicit layout( location ) on every uniform and varying.
# Those are Vulkan rules and not GLSL ones, and without the flag every shader
# "fails" for reasons that have nothing to do with the code.
#
# glslc is optional -- `brew install shaderc` -- so a machine without it skips
# rather than fails.
#---------------------------------------------------------------------------
shaders_compile() {
	local dir bad=0 n=0 shader

	if ! command -v glslc >/dev/null 2>&1; then
		printf '   skipped: glslc not installed (brew install shaderc)\n'
		return 0
	fi

	dir="$( mktemp -d )"

	python3 - "$dir" <<'SHADERS_PY'
import re, sys, pathlib
out = pathlib.Path( sys.argv[ 1 ] )

# Where this repo keeps its GLSL.
FILES = [
	"source/Shaders.cpp",
]

# A shader may be several adjacent raw strings (MSVC caps one literal at about
# 16 KB), so everything up to the terminating semicolon is joined. Nothing
# here is assembled at run time -- there is one pass -- but the joining stays,
# because the day a string grows past the cap is not the day to discover the
# extraction only ever read the first half of it.
named = {}
for f in FILES:
	text = pathlib.Path( f ).read_text()
	for m in re.finditer( r'(\w+)\s*=\s*((?:\s*(?://[^\n]*\n)*\s*R"\(.*?\)")+)\s*;', text, re.S ):
		named[ m.group( 1 ) ] = "".join( re.findall( r'R"\((.*?)\)"', m.group( 2 ), re.S ) )

for name, body in named.items():
	if not ( body.lstrip().startswith( "#version" ) and "void main" in body ):
		continue
	# The vertex shader is the one that writes gl_Position; everything else is
	# a fragment shader. glslc takes the stage from the extension.
	ext = ".vert" if re.search( r"\bgl_Position\s*=", body ) else ".frag"
	( out / ( name + ext ) ).write_text( body )
SHADERS_PY

	for shader in "$dir"/*.vert "$dir"/*.frag; do
		[ -e "$shader" ] || continue
		n=$(( n + 1 ))
		if ! glslc --target-env=opengl4.5 -fauto-map-locations \
			   "$shader" -o /dev/null 2>"$dir/err"; then
			printf '   %s does not compile\n' "$( basename "$shader" )"
			sed "s|$dir/||; s|^|      |" "$dir/err"
			bad=$(( bad + 1 ))
		fi
	done

	if [ "$n" -lt 2 ]; then
		# Fewer than the two shaders this repo has is a FAILURE, not a pass.
		# It means the extraction above has lost track of where the GLSL
		# lives, and a check that silently looks at nothing is worse than no
		# check at all.
		printf '   only %d shaders were extracted -- the extraction has gone stale\n' "$n"
		rm -rf "$dir"
		return 1
	fi

	if [ "$bad" -eq 0 ]; then
		printf '   %d shaders, all compile\n' "$n"
	fi
	rm -rf "$dir"
	return "$bad"
}

step "shaders"
if shaders_compile; then
	pass "every shader compiles"
else
	fail "a shader does not compile"
fi

#---------------------------------------------------------------------------
# The browser demo's copy of the same GLSL.
#
# `demo/plugin.js` cannot include a C++ file, so it carries its own copy of
# both shaders. This compares the two character for character -- reformatting
# counts, deliberately, because "it is only whitespace" is how a real change
# gets waved through. It says nothing about the demo's PORT of the CPU half
# (the frame, both fader laws, the Area solve); only a reader can check that.
#---------------------------------------------------------------------------
step "demo: the browser copy of the shaders"
if [ -f demo/tools/check_shaders.py ]; then
	if python3 demo/tools/check_shaders.py >/tmp/wipe-demo-shaders.log 2>&1; then
		pass "$( tail -1 /tmp/wipe-demo-shaders.log )"
	else
		fail "the demo's shaders have drifted -- see /tmp/wipe-demo-shaders.log"
		tail -12 /tmp/wipe-demo-shaders.log
	fi
else
	printf '   skipped: no demo/\n'
fi

#---------------------------------------------------------------------------
# A fresh universal Release build -- the one that ships. The dev build in
# build/ is arm64 only and is not what any of the binary checks below should
# be looking at.
#---------------------------------------------------------------------------
step "build"
if [ ! -d "$BUILD" ]; then
	cmake -B "$BUILD" -DCMAKE_BUILD_TYPE=Release >/dev/null 2>&1
fi
if cmake --build "$BUILD" --parallel >/dev/null 2>&1; then
	pass "universal Release build"
else
	fail "build failed -- run: cmake --build $BUILD"
	exit 1
fi

WPTEST="$BUILD/wptest"

step "suites"
for t in names mixer ends edge area softness border modulation flipflop host clock speed glstate construct cache cpu; do
	if "$WPTEST" --$t >/dev/null 2>&1; then pass "wptest --$t"; else fail "wptest --$t"; fi
done

#---------------------------------------------------------------------------
# Resolume draws each instant two or more times -- preview, output,
# thumbnails -- with SetTime repeating the same time. Anything stepped per
# CALL rather than per elapsed time (the modulator's integrated phase here,
# the flip-flop's memory, the Area law's cache) would run three times fast
# under that. A take with the fader crossing both ends under Flip-Flop, Area
# law, and Mod Speed ramping is rendered through --pipe once per instant and
# three times per instant: the bytes must match. The negative control is the
# same take at a third of the frame rate, which is what a per-call integrator
# would see, and must not.
#---------------------------------------------------------------------------
step "repeat: once and three times per host instant"
rtmp=$(mktemp -d)
cat >"$rtmp/cues.txt" <<'CUES'
0 Pattern 4
0 Law 1
0 Softness 0.2
0 Border Width 0.1
0 Mod Amount 0.3
0 Flip-Flop 1
0 Opacity 0
12 Opacity 1
24 Opacity 0
36 Opacity 0.6
0 Mod Speed 0.2
36 Mod Speed 0.9
CUES
rframe=$(( 320 * 180 * 4 ))
take() { head -c $(( rframe * 40 )) /dev/zero | "$WPTEST" --pipe --size 320x180 --script "$rtmp/cues.txt" "$@" 2>/dev/null; }
take --repeat 1 >"$rtmp/once.raw"
take --repeat 3 >"$rtmp/thrice.raw"
take --repeat 1 --fps 20 >"$rtmp/slow.raw"
rsize=$(wc -c <"$rtmp/once.raw" | tr -d ' ')
if [ "$rsize" -eq $(( rframe * 40 )) ] && cmp -s "$rtmp/once.raw" "$rtmp/thrice.raw"; then
	pass "40 frames drawn once and three times per instant are byte-identical"
else
	fail "drawing each instant three times changed the take ($rsize bytes) -- something is stepped per call"
fi
if cmp -s "$rtmp/once.raw" "$rtmp/slow.raw"; then
	fail "negative control: the same take at 20 fps is identical, so the comparison cannot see time"
else
	pass "negative control: the same take at 20 fps differs"
fi
rm -rf "$rtmp"

#---------------------------------------------------------------------------
# The same suites on Apple's SOFTWARE renderer, which is what GitHub's
# GPU-less macOS runner falls back to. Its interpolated uv is good only to the
# GL spec's 1 part in 10^5 (the GPU's is good to a float ULP), and --area
# failed in CI on exactly that before its tolerance allowed for it. Running
# here too means a check calibrated on this Mac's GPU fails on this Mac.
#---------------------------------------------------------------------------
step "software renderer"
if [ "$(uname)" = "Darwin" ]; then
	for t in mixer ends edge area softness border modulation flipflop host speed glstate cache cpu; do
		if WPTEST_RENDERER=software "$WPTEST" --$t >/dev/null 2>&1; then
			pass "wptest --$t (software)"
		else
			fail "wptest --$t on the software renderer -- run: WPTEST_RENDERER=software $WPTEST --$t"
		fi
	done
fi

step "sweep"
if python3 tools/sweep.py --binary "$WPTEST" --size 480x270 >/tmp/wipe-sweep.txt 2>&1; then
	pass "$( tail -1 /tmp/wipe-sweep.txt )"
else
	echo "   *** dead controls, see /tmp/wipe-sweep.txt"
	tail -4 /tmp/wipe-sweep.txt | sed 's/^/   /'
	fail "tools/sweep.py reports a dead control"
fi

BUNDLE="$BUILD/Wipe.bundle"
BIN="$BUNDLE/Contents/MacOS/Wipe"

if [ "$(uname)" = "Darwin" ] && [ -d "$BUNDLE" ]; then
	step "registration"
	# `nm ... | grep -q X` FAILS when grep FINDS its match under
	# `set -o pipefail`: grep exits at once, nm takes SIGPIPE, and the
	# pipeline reports that failure. Capture and match instead of piping.
	syms=$(nm -gU "$BIN" 2>/dev/null)
	case "$syms" in
		*_plugMain*) pass "exports plugMain" ;;
		*) fail "no plugMain -- the bundle contains no plugin" ;;
	esac

	step "lipo"
	archs=$(lipo -archs "$BIN" 2>/dev/null)
	case "$archs" in *arm64*) pass "arm64 present" ;; *) fail "no arm64 (got: $archs)" ;; esac
	case "$archs" in *x86_64*) pass "x86_64 present" ;; *) fail "no x86_64 (got: $archs) -- a universal build was asked for" ;; esac

	step "plist"
	exe=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$BUNDLE/Contents/Info.plist" 2>/dev/null)
	if [ -n "$exe" ] && [ -f "$BUNDLE/Contents/MacOS/$exe" ]; then
		pass "CFBundleExecutable ($exe) is on disk"
	else
		fail "CFBundleExecutable is '$exe' but no such binary exists -- codesign will fail after the tag"
	fi
	ident=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUNDLE/Contents/Info.plist" 2>/dev/null)
	if [ "$ident" = "com.stoatworks.ffgl.wipe" ]; then
		pass "CFBundleIdentifier is $ident"
	else
		fail "CFBundleIdentifier is '$ident'"
	fi

	step "codesign"
	tmp=$(mktemp -d)
	cp -R "$BUNDLE" "$tmp/" 2>/dev/null
	if codesign --force --sign - --timestamp=none "$tmp/Wipe.bundle" >/dev/null 2>&1; then
		pass "ad-hoc signs (the command the release job runs)"
	else
		fail "ad-hoc signing failed"
	fi
	rm -rf "$tmp"

	step "oxbow"
	# The name, id, type and input count as a HOST reads them. A bundle can
	# build, export plugMain and still register itself under the wrong name
	# or -- the one that matters here -- the wrong TYPE, and nothing else in
	# this script would notice.
	OXBOW="${OXBOW:-$OXBOW_REPO/build/oxbow}"
	if [ -x "$OXBOW" ]; then
		out=$("$OXBOW" probe "$BUNDLE" 2>&1)
		case "$out" in
			*"SW Wipe"*) pass "the host sees the name SW Wipe" ;;
			*) fail "wrong or missing name -- see: $OXBOW probe $BUNDLE" ;;
		esac
		case "$out" in
			*"WP01"*) pass "the host sees the id WP01" ;;
			*) fail "wrong or missing id" ;;
		esac
		case "$out" in
			*"type:        mixer"*) pass "the host sees a MIXER" ;;
			*) fail "wrong plugin type -- FF_MIXER is the 8th argument of CFFGLPluginInfo" ;;
		esac
		case "$out" in
			*"inputs:      2..2"*) pass "the host is told to give it two inputs" ;;
			*) fail "wrong input count -- SetMinInputs/SetMaxInputs are separate from the type" ;;
		esac
		# Arena hides a mixer's parameter 0, and the fader is the one control
		# that may stay hidden: Arena drives Opacity by name. This reads the
		# declaration.
		case "$out" in
			*"[ 0] Opacity "*) pass "parameter 0, which Arena hides, is Opacity" ;;
			*) fail "parameter 0 is not Opacity -- Arena hides a mixer's first parameter, so only the fader may sit there" ;;
		esac
	else
		printf '   skipped: oxbow not built at %s\n' "$OXBOW"
	fi
fi

#---------------------------------------------------------------------------
# The OpenFX bundle.
#
# cmake/InfoOFX.plist.in is copied from repo to repo, and the version it is
# usually copied from had the PREVIOUS plugin's name hardcoded into
# CFBundleExecutable. That does not fail the build: the bundle assembles, lipo
# and nm both pass, and a host loads it. It fails at RELEASE time, in codesign,
# with "code object is not signed at all / In subcomponent: .../<name>.ofx" --
# because codesign reads the plist, looks for an executable that is not there,
# and treats the real binary as a nested object that should have been signed
# first. Nothing in that message mentions the plist. So: check the plist
# against the binary on disk, and run the exact codesign the release job runs,
# against a COPY.
#
# Then load it the way a host does. The fleet's ofxprobe instantiates only the
# Filter context, and this is a Transition, so it can only describe it -- which
# still proves it loads, registers, and declares the contexts it should. Point
# OFXPROBE at a probe that can host the Transition context (its usage mentions
# --context) and this also renders one half-way through and checks the ends
# pass their input through.
#---------------------------------------------------------------------------
OFX_BUNDLE="$BUILD/Wipe.ofx.bundle"
OFX_BIN="$OFX_BUNDLE/Contents/MacOS/Wipe.ofx"
if [ "$(uname)" = "Darwin" ]; then
	step "openfx"
	if [ ! -f "$OFX_BIN" ]; then
		fail "no OpenFX bundle at $OFX_BUNDLE (configured with -DBUILD_OFX=OFF?)"
	else
		archs=$(lipo -archs "$OFX_BIN" 2>/dev/null)
		case "$archs" in *arm64*) pass "OpenFX arm64 present" ;; *) fail "OpenFX: no arm64 (got: $archs)" ;; esac
		case "$archs" in *x86_64*) pass "OpenFX x86_64 present" ;; *) fail "OpenFX: no x86_64 (got: $archs)" ;; esac

		# Captured, not piped into grep -q: see the registration step.
		syms=$(nm -gU "$OFX_BIN" 2>/dev/null)
		case "$syms" in
			*_OfxGetPlugin*) pass "exports OfxGetPlugin" ;;
			*) fail "no OfxGetPlugin -- no OFX host will see a plugin" ;;
		esac

		named=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$OFX_BUNDLE/Contents/Info.plist" 2>/dev/null)
		ident=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$OFX_BUNDLE/Contents/Info.plist" 2>/dev/null)
		if [ -n "$named" ] && [ -f "$OFX_BUNDLE/Contents/MacOS/$named" ]; then
			pass "CFBundleExecutable ($named) is on disk"
		else
			fail "CFBundleExecutable is '$named' but no such binary exists -- codesign will fail after the tag"
		fi
		if [ "$ident" = "com.stoatworks.wipe.ofx" ]; then
			pass "CFBundleIdentifier is $ident"
		else
			fail "CFBundleIdentifier is '$ident'"
		fi

		tmp=$(mktemp -d)
		cp -R "$OFX_BUNDLE" "$tmp/"
		if codesign --force --sign - --timestamp=none "$tmp/Wipe.ofx.bundle" >/dev/null 2>&1; then
			pass "the OpenFX bundle ad-hoc signs (the command the release job runs)"
		else
			fail "the OpenFX bundle will not codesign"
			codesign --force --sign - --timestamp=none "$tmp/Wipe.ofx.bundle" 2>&1 | sed 's/^/       /'
		fi

		OFXPROBE="${OFXPROBE:-$BRIDGE/build/ofxprobe}"
		if [ ! -x "$OFXPROBE" ]; then
			printf '   skipped: ofxprobe not built at %s -- the OpenFX bundle is unloaded\n' "$OFXPROBE"
		else
			# A scratch directory holding only this bundle, so an installed copy
			# under /Library/OFX/Plugins cannot answer in its place: --dir adds a
			# path, it does not replace the system ones.
			only="$tmp/only"
			mkdir -p "$only"
			cp -R "$OFX_BUNDLE" "$only/"
			usage=$("$OFXPROBE" --help 2>&1)
			case "$usage" in *--no-system-dirs*) isolate="--no-system-dirs" ;; *) isolate="" ;; esac
			listing=$("$OFXPROBE" $isolate --dir "$only" 2>&1)
			case "$listing" in
				*"com.stoatworks.wipe"*"$only/Wipe.ofx.bundle"*) pass "a host loads it as com.stoatworks.wipe" ;;
				*) fail "the host did not load com.stoatworks.wipe from this build"; printf '%s\n' "$listing" | sed -n '1,12s/^/       /p' ;;
			esac
			case "$listing" in
				*"OfxImageEffectContextTransition"*"OfxImageEffectContextGeneral"*) pass "and sees the Transition and General contexts" ;;
				*) fail "the Transition/General contexts are not declared" ;;
			esac

			case "$usage" in
				*--context*)
					frame="$only/half.ppm"
					rendered=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context transition \
					           --size 320x180 --transition 0.5 --out-only "$frame" 2>&1)
					from=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context transition \
					       --size 320x180 --transition 0 2>&1)
					to=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context transition \
					     --size 320x180 --transition 1 2>&1)
					hashOf() { printf '%s\n' "$1" | sed -n 's/.*out hash *//p'; }
					case "$rendered" in
						*"rendered 320x180"*) pass "it renders a Transition half-way ($(hashOf "$rendered"))" ;;
						*) fail "the Transition did not render"; printf '%s\n' "$rendered" | sed 's/^/       /' | tail -8 ;;
					esac
					if [ -n "$(hashOf "$from")" ] && [ "$(hashOf "$from")" != "$(hashOf "$to")" ] \
					   && [ "$(hashOf "$rendered")" != "$(hashOf "$from")" ] && [ "$(hashOf "$rendered")" != "$(hashOf "$to")" ]; then
						pass "Transition 0, 0.5 and 1 are three different pictures"
					else
						fail "Transition 0, 0.5 and 1 did not give three different pictures"
					fi

					# Resolve's Fusion page provides NO frame rate on any clip, only
					# on the effect (measured in Resolve 21.1), and a getter that
					# throws out of render fails the whole comp. A probe with
					# --quirks fusion is stricter than Fusion: it withholds the
					# effect's rate too, so no rate is left. The General context is
					# the one Fusion uses; the Transition context is where the
					# probe can feed both inputs, so that is where the picture is
					# checked: with no rate, Mod Speed must fall back to 24 fps --
					# the same frame a host reporting 24 gets.
					case "$usage" in
						*--quirks*)
							mod="--set modAmount=0.3 --set modSpeed=0.25"
							general=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context general \
							          --quirks fusion --size 320x180 --transition 0.5 --time 5 $mod 2>&1)
							case "$general" in
								*"rendered 320x180"*) pass "General context renders with no frame rate (--quirks fusion)" ;;
								*) fail "the General context fails without a frame rate (--quirks fusion)"; printf '%s\n' "$general" | sed 's/^/       /' | tail -4 ;;
							esac
							quirk=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context transition \
							        --quirks fusion --size 320x180 --transition 0.5 --time 5 $mod 2>&1)
							at24=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context transition \
							       --frame-rate 24 --size 320x180 --transition 0.5 --time 5 $mod 2>&1)
							at25=$("$OFXPROBE" $isolate --dir "$only" --render com.stoatworks.wipe --context transition \
							       --frame-rate 25 --size 320x180 --transition 0.5 --time 5 $mod 2>&1)
							if [ -n "$(hashOf "$quirk")" ] && [ "$(hashOf "$quirk")" = "$(hashOf "$at24")" ] \
							   && [ "$(hashOf "$quirk")" != "$(hashOf "$at25")" ]; then
								pass "with no frame rate the modulator runs at 24 fps (= a 24 fps host, != 25)"
							else
								fail "with no frame rate the picture is not the 24 fps one"
								printf '%s\n' "$quirk" | sed 's/^/       /' | tail -4
							fi
							;;
						*)
							printf '   skipped: %s has no --quirks -- the no-frame-rate case is unchecked\n' "$OFXPROBE"
							;;
					esac
					;;
				*)
					printf '   skipped: %s hosts the Filter context only -- the Transition is described, not rendered\n' "$OFXPROBE"
					;;
			esac
		fi
		rm -rf "$tmp"
	fi
fi

step "bench"
"$WPTEST" --bench --frames 60 2>&1 | sed -n '3,17p' | sed 's/^/   /'

printf '\n'
if [ "$failures" -eq 0 ]; then
	printf '\033[32mall checks passed\033[0m\n'
else
	printf '\033[31m%d check(s) failed\033[0m\n' "$failures"
fi
exit $(( failures > 0 ? 1 : 0 ))
