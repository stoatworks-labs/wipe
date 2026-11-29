#pragma once

#include <FFGLSDK.h>

//AFTER the SDK: this header names FFUInt32 and does not pull the SDK in
//itself, so an include placed above it fails with "unknown type name" errors
//that point at the About block rather than at the include order.
#include "StoatworksAboutParams.h"
#include "Pass.h"
#include "Timing.h"
#include "Waveform.h"

#include <string>

/**
    Wipe -- a vision mixer's analogue pattern generator, as an FFGL **mixer**
    for Resolume.

    A 1970s vision mixer did not store its wipes as pictures. It made them
    live from a few waveform generators running at line and field rate --
    ramps and parabolas -- combined in a small analogue matrix and compared
    against the fader's level. Where the waveform was below the level you saw
    B; above it, A. Every pattern here is a formula in those waveforms, and
    everything else -- softness, the border, the modulation -- falls out of
    the comparator and the waveform's slope.

    **This is the fleet's second FF_MIXER.** Read the mixer section of
    genlock's AGENTS.md before changing `ProcessOpenGL`: what is written there
    was measured, and several things the SDK's headers imply are not true.
*/
class Wipe : public CFFGLPlugin
{
public:
	Wipe();

	//CFFGLPlugin
	FFResult InitGL( const FFGLViewportStruct* vp ) override;
	FFResult ProcessOpenGL( ProcessOpenGLStruct* pGL ) override;
	FFResult DeInitGL() override;

	FFResult SetFloatParameter( unsigned int index, float value ) override;
	float GetFloatParameter( unsigned int index ) override;
	FFResult SetTime( double time ) override;

	/// None of these change a pixel. They exist so that ONE session in front
	/// of Resolume leaves a log that answers the things about mixers this
	/// repo has never been able to measure.
	void SetHostInfo( const char* hostname, const char* version ) override;
	void SetBeatInfo( float bpm, float barPhase ) override;
	void SetSampleRate( unsigned int sampleRate ) override;

	char* GetTextParameter( unsigned int index ) override;

	/// Declared only so the About line can accept its own default.
	/// instantiateGL pushes every declared default back through the setters
	/// and deletes the whole instance if one fails, and CFFGLPlugin's
	/// SetTextParameter is a stub that returns exactly that failure.
	FFResult SetTextParameter( unsigned int index, const char* value ) override;

	/// Optional, not required -- see genlock's AGENTS.md. A four-character
	/// label for a host with no room for "SW Wipe".
	const char* GetShortName() override
	{
		return "Wipe";
	}

	/// What the last rendered frame actually used, for the harness: the
	/// derived frame, the level, and the comparators in W units. A check
	/// that disagrees with the picture can then say WHICH side is wrong.
	struct State
	{
		wipe::Frame frame;
		wipe::Derived derived;
		double level      = 0.0;
		double softW      = 0.0;
		double borderW    = 0.0;
		double borderSoftW = 0.0;
		double modW       = 0.0;
		double modPhase   = 0.0;
		bool effectiveReverse = false;
		bool flipped      = false;
		int transitions   = 0;
		double elapsedSeconds = 0.0;
		int areaSolves    = 0;///< how many times the Area law has been solved, cache misses included
	};
	const State& StateForTest() const
	{
		return lastState;
	}

	/// Clock test hook. The offline harness DECLARES its unit rather than
	/// leaving the calibration to infer one.
	void SetClockScaleForTest( double scale )
	{
		clock.SetScaleForTest( scale );
	}

	const wipe::timing::Clock& ClockForTest() const
	{
		return clock;
	}

	/// In the order the host shows them. Arena keys saved values by NAME, so
	/// a composition saved with an older order loads with the same look.
	///
	/// **Index 0 is the fader, because Arena hides a mixer's index 0.**
	/// Arena does not show a mixer's FIRST parameter, on its panel or over
	/// REST (measured on genlock, on this plugin and on penumbra, Arena 7.27.1
	/// on Windows and 7.29 on the Mac), so whatever sits there cannot be
	/// reached from Arena, REST or Companion. The fader is the one control that
	/// may stay hidden: the layer's own opacity fader already drives it, by
	/// name. The SDK's own mixers put their mix value there too (ffglqs's
	/// `mixVal`, the Add example's `Opacity`). Until v0.2.0 index 0 was Aspect
	/// Comp, parked as "harmless if never reached", so nobody could turn it
	/// off. Arena does not drive index 0: logging builds in Arena 7.29 on the
	/// Mac saw v0.2.0's Aspect Comp written once at load, with its default,
	/// and never again, through fader moves and two transitions. What Arena
	/// drives is the control NAMED `Opacity`, wherever it sits: from the
	/// layer's opacity fader (genlock and Wipe, 7.27.1; Wipe, 7.29) and from a
	/// transition (Wipe, 7.29: at index 4 in v0.2.0, at index 0 now). So the
	/// name is load-bearing. The Fader group comes to the front with it,
	/// because a host groups RUNS of same-group ids. `wptest --names` pins the
	/// order by literal id; `wptest --host` sets index 0 by index, a layout
	/// check for a host that drives a mixer's first parameter that way, which
	/// Arena does not.
	enum ParamID : FFUInt32
	{
		//Fader. Opacity first: see above.
		PT_OPACITY,///< the fader: hidden at index 0; Arena drives it by NAME, from the layer's fader and transitions
		PT_LAW,

		//Pattern
		PT_ASPECT_COMP,
		PT_PATTERN,
		PT_REVERSE,
		PT_FLIPFLOP,

		//Edge
		PT_SOFTNESS,
		PT_BORDER_WIDTH,
		PT_BORDER_SOFT,
		PT_BORDER_R,
		PT_BORDER_G,
		PT_BORDER_B,

		//Positioner
		PT_CENTRE_X,
		PT_CENTRE_Y,
		PT_ROTATION,
		PT_ASPECT,

		//Modulation
		PT_MOD_AMOUNT,
		PT_MOD_FREQ,
		PT_MOD_SPEED,
		PT_MULT_H,
		PT_MULT_V,

		//About. Last in the enum so nothing before it ever moves.
		PT_ABOUT_FIRST,
		PT_COUNT = PT_ABOUT_FIRST + stoatworks::about::kParamCount
	};

private:
	/// The parameters as Pass.h's HostValues: what BeginPass reads.
	wipe::HostValues hostValues() const;

	ffglex::FFGLShader shader;
	ffglex::FFGLScreenQuad quad;

	wipe::timing::Clock clock;
	/// The modulator's phase, integrated over the host's time (Timing.h).
	wipe::timing::Phase modPhase;
	State lastState;

	float params[ PT_COUNT ] = {};

	/// Flip-Flop: which end the fader last rested at (-1: neither yet), and
	/// whether the alternate transition is the current one.
	int lastEnd  = -1;
	bool flipped = false;
	int transitions = 0;

	/// The Area law's solve is cached: it costs real CPU time and most
	/// frames change nothing.
	struct AreaCache
	{
		bool valid = false;
		wipe::Frame frame;
		double position = -1.0;
		double softW    = -1.0;
		double level    = 0.0;
	} areaCache;

	/// GetTextParameter hands the host a bare pointer, so the string has to
	/// outlive the call.
	std::string aboutText;
};
