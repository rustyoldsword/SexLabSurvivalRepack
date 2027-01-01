#pragma once

// The player's side of an ass slap (Papyrus _SLS_SlapAnim).
//
// Flinch: a short jerk of the upper body on top of whatever she is doing. It turns XPMSSE's "CME Spine1 [Spn1]" node,
// which no animation drives and which carries chest, arms and head only, so legs, movement and controls are untouched.
// The node is written directly: nothing goes into the save (a NiOverride transform would).
//
// WatchReaction: while the full-body reaction clip plays (she stood still), any movement input ends it at once.
//
// Route / GlideTo: the attacker gets round to her side on his own feet (SlapRoute.h); he is never set there at once.
namespace SLSFW::Slap
{
	void Load();   // kDataLoaded: hooks PlayerCharacter::Update
	void Reset();  // new game / save loaded

	bool IsPlayerMoving();
	bool IsPlayerKnockedDown();
	void Flinch();
	void WatchReaction(float a_seconds);

	std::vector<float> Route(RE::Actor* a_speaker, bool a_front = false);  // [Place, side, front, distance]: his next step in the player's frame
	bool               IsPassing(RE::Actor* a_speaker, float a_reach);
	float              GlideTo(RE::Actor* a_speaker, bool a_toSpot, bool a_front = false);  // seconds it takes
}
