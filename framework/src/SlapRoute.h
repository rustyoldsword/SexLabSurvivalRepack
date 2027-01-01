#pragma once

#include <algorithm>
#include <cmath>

// The way an NPC takes to the slap spot, as plain geometry (no game types: tests\slap_route_test.cpp runs it offline).
//
// The paired clips need the attacker 54 left of and 27 behind the victim, both facing the same way. Until 0.9.7 he was
// simply set there, so from in front of her he jumped behind her back (owner, 2026-12-24). Now he runs around her, and
// only the last steps are a short glide no faster than a step.
//
// Offsets are in the victim's own frame: side = to her right, front = ahead of her. Headings are the game's: radians,
// clockwise, 0 = north (+Y).
namespace SLSFW::Slap
{
	inline constexpr float kPi = 3.14159265f;

	struct Offset
	{
		float side{ 0.0f };
		float front{ 0.0f };
	};

	inline constexpr Offset kSpot{ -54.0f, -27.0f };
	// the frontal slap (0.9.9): he faces her. Same clip; its palm crosses in front of him at chest height, 18 to his right and
	// 47 ahead, 0.52 s in (SLS_integration\tools\slap_reach.py)
	inline constexpr Offset kFrontSpot{ 10.0f, 58.0f };
	inline constexpr float  kRing = 75.0f;                  // he keeps this far from her on the way round
	inline constexpr float  kLead = 50.0f * kPi / 180.0f;  // each step points this far ahead of him along the ring
	inline constexpr float  kSpotRadius = 22.0f;            // near enough to glide the rest
	inline constexpr float  kReach = 95.0f;
	inline constexpr float  kMaxStep = 30.0f;  // height difference
	inline constexpr float  kGlideSpeed = 120.0f;                // units a second
	inline constexpr float  kGlideTurn = 270.0f * kPi / 180.0f;  // radians a second
	inline constexpr float  kQuickTurn = 540.0f * kPi / 180.0f;  // the turn after somebody who is walking away
	inline constexpr float  kLanding = 0.35f;                    // seconds until the palm lands
	inline constexpr float  kWalking = 30.0f;                    // units a second: she really moves, not pushes against him

	enum class Place
	{
		kAway = 0,    // out of reach or in front of her
		kBeside = 1,  // beside or behind her, the palm reaches
		kSpot = 2     // where the paired clips want him
	};

	inline float Wrap(float a_angle)
	{
		a_angle = std::remainder(a_angle, 2.0f * kPi);
		return a_angle;
	}

	inline Offset ToLocal(float a_dx, float a_dy, float a_heading)
	{
		const float s = std::sin(a_heading);
		const float c = std::cos(a_heading);
		return { a_dx * c - a_dy * s, a_dx * s + a_dy * c };
	}

	// back to a world offset
	inline Offset ToWorld(const Offset& a_local, float a_heading)
	{
		const float s = std::sin(a_heading);
		const float c = std::cos(a_heading);
		return { a_local.side * c + a_local.front * s, -a_local.side * s + a_local.front * c };
	}

	inline float Length(const Offset& a_offset) { return std::hypot(a_offset.side, a_offset.front); }

	// she is on the move and will be past him when the palm lands (a_velocity in her own frame, units a second)
	inline bool Passing(const Offset& a_at, const Offset& a_velocity, float a_reach)
	{
		return Length(a_velocity) > kWalking && Length(a_at) <= a_reach && a_at.front - a_velocity.front * kLanding <= 10.0f;
	}

	inline Place Where(const Offset& a_at, float a_dz, const Offset& a_velocity)
	{
		if (std::abs(a_dz) > kMaxStep) {
			return Place::kAway;
		}
		if (Length({ a_at.side - kSpot.side, a_at.front - kSpot.front }) <= kSpotRadius) {
			return Place::kSpot;
		}
		const bool beside = Length(a_at) <= kReach && a_at.front <= 10.0f;
		return beside || Passing(a_at, a_velocity, kReach) ? Place::kBeside : Place::kAway;
	}

	// the same for the frontal slap: kBeside is within reach, in front of or next to her
	inline Place WhereFront(const Offset& a_at, float a_dz, const Offset& a_velocity)
	{
		if (std::abs(a_dz) > kMaxStep) {
			return Place::kAway;
		}
		if (Length({ a_at.side - kFrontSpot.side, a_at.front - kFrontSpot.front }) <= kSpotRadius) {
			return Place::kSpot;
		}
		const bool ahead = Length(a_at) <= kReach && a_at.front >= 10.0f;
		return ahead || Passing(a_at, a_velocity, kReach) ? Place::kBeside : Place::kAway;
	}

	// where to send him next: around her by the shorter side, never through her
	inline Offset NextStep(const Offset& a_at, const Offset& a_spot = kSpot)
	{
		const float at = std::atan2(a_at.side, a_at.front);
		const float left = Wrap(std::atan2(a_spot.side, a_spot.front) - at);
		if (std::abs(left) <= kLead) {
			return a_spot;
		}
		const float next = at + std::copysign(kLead, left);
		return { kRing * std::sin(next), kRing * std::cos(next) };
	}

	// seconds the last correction takes at walking pace
	inline float GlideLength(float a_distance, float a_turn, float a_turnSpeed = kGlideTurn)
	{
		return std::max(a_distance / kGlideSpeed, std::abs(a_turn) / a_turnSpeed);
	}

	inline float GlidePart(float a_time, float a_length)
	{
		return a_length > 0.0f ? std::clamp(a_time / a_length, 0.0f, 1.0f) : 1.0f;
	}
}
