#pragma once

/**
    The host's clock, and the one phase Wipe takes from it.

    A wipe is static: the fader decides the picture, and nothing here moves
    on its own except the **modulator**, whose sine slides along the edge at
    `Mod Speed`. That one phase is enough to inherit both of the fleet's
    clock lessons, so they are inherited whole:

    - **Resolume hands over milliseconds, not seconds.** The FFGL header never
      says which, and hosts disagree. `Clock` settles the unit by watching the
      host's clock against a real one for a few frames -- the ratio names the
      unit -- exactly as tinsel and genlock do.
    - **A float cannot hold the host's clock.** Resolume counts milliseconds
      from the start of the session, and past about 4.99e8 ms -- a little under
      six days -- a 32-bit float can no longer represent consecutive
      milliseconds at all. Anything computed from an absolute host time in
      float stops moving. So time here is kept **frame-relative**: the first
      reading becomes the epoch, everything downstream is `now - epoch`, and
      the reduction to a phase happens in **double** before any float ever
      sees it. Until the unit is settled that reading is the wall clock's, so
      the epoch is moved on the frame the host's clock takes over, and
      `elapsed` carries on by that frame's own step on the host's clock
      instead of jumping to the host's absolute time (about 88,000 s on a Mac
      Arena a minute after launch, measured on genlock). `wptest --clock`.

    What the shader is handed is never a time. It is a phase already reduced
    into [0, 1), so the float it arrives in has its full precision available
    for the part that matters.

    And the FFGL build's phase is **integrated**, not `speed x elapsed`: each
    new host instant adds the speed times the time since the last one (see
    `Phase`). The two agree while Mod Speed holds still; when it moves, the
    product jumps by the change times the whole elapsed time -- ten minutes
    in, one step of the slider was 2.4 cycles, so turning the knob made the
    wobble leap about at random. A repeated draw of the same instant adds
    nothing. The OpenFX build keeps `ModPhase( frame time, speed )`, because
    an OpenFX host renders frames alone, out of order, on several threads.
*/
namespace wipe::timing
{

/// The host's clock, in seconds, with its unit worked out by observation.
class Clock
{
public:
	/// Called from the plugin's SetTime with whatever the host said.
	void Observe( double hostTime );

	/// Advance to this frame. Must be called once per ProcessOpenGL, after
	/// Observe. Returns seconds since the epoch.
	double Tick();

	/// Seconds since the epoch, as of the last Tick.
	double Elapsed() const
	{
		return elapsed;
	}

	/// The multiplier taking the host's unit to seconds: 1.0 for seconds,
	/// 0.001 for milliseconds, 0 while undecided. Declared rather than
	/// inferred by the offline harness, which knows it sends seconds.
	void SetScaleForTest( double scale )
	{
		scale_ = scale;
	}

	double Scale() const
	{
		return scale_;
	}

	/// Whether the host has ever called SetTime, and what it last said. Only
	/// the diagnostics log reads these. Resolume Arena 7.27.1 drives a MIXER's
	/// clock every frame, in milliseconds (measured on genlock); whether it
	/// does the same for this one is what the log would confirm.
	bool Observed() const
	{
		return raw_ >= 0.0;
	}

	double Raw() const
	{
		return raw_;
	}

	void Votes( int& seconds, int& millis ) const
	{
		seconds = secondsVotes_;
		millis  = millisVotes_;
	}

private:
	double raw_        = -1.0;///< the host's last reading, in the host's unit
	double lastRaw_    = -1.0;
	double lastWall_   = -1.0;
	double wallStart_  = -1.0;
	double scale_      = 0.0;
	double epoch_      = 0.0;
	bool epochSet_     = false;
	bool epochHost_    = false;///< whether the epoch is on the host's clock or the wall's
	int secondsVotes_  = 0;
	int millisVotes_   = 0;
	double elapsed     = 0.0;
};

/// The modulator's phase, in cycles, reduced into [0, 1). Reduced in double,
/// from an elapsed time that is already frame-relative. The OpenFX build's
/// phase: a function of the frame's time alone.
double ModPhase( double elapsedSeconds, double cyclesPerSecond );

/// The FFGL build's phase: a free-running oscillator whose speed can be
/// turned while it runs. Each call adds `cyclesPerSecond` times the elapsed
/// time since the previous call, so moving the speed changes the RATE from
/// that frame on and never the phase already reached. A call at the same
/// elapsed time -- Resolume drawing one instant for its preview, its output
/// and a thumbnail -- adds nothing. While the speed holds still it is
/// `ModPhase( elapsed, speed )`.
class Phase
{
public:
	double Advance( double elapsedSeconds, double cyclesPerSecond );

	double Cycles() const
	{
		return cycles_;
	}

private:
	double cycles_      = 0.0;///< in [0, 1)
	double lastElapsed_ = 0.0;
	bool started_       = false;
};

/// A positive remainder. `fmod` keeps the sign of the numerator, so a
/// negative rate -- or a host that scrubs backwards -- would otherwise put
/// the phase outside its own period.
double PositiveMod( double value, double period );

} // namespace wipe::timing
