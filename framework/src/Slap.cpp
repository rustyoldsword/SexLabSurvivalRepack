#include "Slap.h"

#include "SlapRoute.h"

namespace SLSFW::Slap
{
	namespace
	{
		constexpr auto  kNode = "CME Spine1 [Spn1]"sv;
		constexpr float kPeakDegrees = 13.0f;
		constexpr float kRise = 0.07f;
		constexpr float kLength = 0.60f;

		// main thread only (PlayerCharacter::Update); Papyrus asks through the atomics
		std::atomic_bool        g_flinchAsked{ false };
		std::atomic<float>      g_watch{ 0.0f };
		float                   g_time{ -1.0f };
		RE::NiPointer<RE::NiAVObject> g_node;
		RE::NiMatrix3           g_base;

		struct Glide
		{
			RE::ActorHandle actor;
			float           x{ 0.0f }, y{ 0.0f }, heading{ 0.0f };  // where it starts
			float           dx{ 0.0f }, dy{ 0.0f }, turn{ 0.0f };   // how far it goes
			float           time{ 0.0f }, length{ 0.0f };
		};
		std::mutex           g_glideLock;
		std::optional<Glide> g_glide;

		bool WantsToMove()
		{
			const auto* controls = RE::PlayerControls::GetSingleton();
			if (!controls) {
				return false;
			}
			const auto& move = controls->data.moveInputVec;
			return controls->data.autoMove || std::abs(move.x) > 0.1f || std::abs(move.y) > 0.1f;
		}

		// degrees at a time: a fast jerk back, then a damped swing that crosses zero once
		float Angle(float a_time)
		{
			if (a_time < kRise) {
				const float t = a_time / kRise;
				return kPeakDegrees * t * t * (3.0f - 2.0f * t);
			}
			const float t = a_time - kRise;
			const float fade = 1.0f - t / (kLength - kRise);
			return kPeakDegrees * std::exp(-5.0f * t) * std::cos(9.0f * t) * std::max(0.0f, fade);
		}

		// a_base turned about its own X axis (the spine bones' left-right axis; positive leans back)
		RE::NiMatrix3 Lean(const RE::NiMatrix3& a_base, float a_degrees)
		{
			const float   c = std::cos(a_degrees * kPi / 180.0f);
			const float   s = std::sin(a_degrees * kPi / 180.0f);
			RE::NiMatrix3 out = a_base;
			for (int row = 0; row < 3; ++row) {
				out.entry[row][1] = a_base.entry[row][1] * c + a_base.entry[row][2] * s;
				out.entry[row][2] = a_base.entry[row][2] * c - a_base.entry[row][1] * s;
			}
			return out;
		}

		void EndFlinch()
		{
			if (g_node) {
				g_node->local.rotate = g_base;
				g_node.reset();
			}
			g_time = -1.0f;
		}

		void UpdateFlinch(RE::PlayerCharacter* a_player, float a_delta)
		{
			if (g_flinchAsked.exchange(false)) {
				EndFlinch();  // a second slap starts over from the rest pose
				auto* root = a_player->Get3D(false);
				auto* node = root ? root->GetObjectByName(kNode) : nullptr;
				if (node) {
					g_node.reset(node);
					g_base = node->local.rotate;
					g_time = 0.0f;
				}
			}
			if (g_time < 0.0f) {
				return;
			}
			g_time += a_delta;
			if (g_time >= kLength) {
				EndFlinch();
				return;
			}
			g_node->local.rotate = Lean(g_base, Angle(g_time));
		}

		void UpdateWatch(RE::PlayerCharacter* a_player, float a_delta)
		{
			const float left = g_watch.load();
			if (left <= 0.0f) {
				return;
			}
			if (WantsToMove()) {
				g_watch = 0.0f;
				a_player->NotifyAnimationGraph("IdleForceDefaultState");
				return;
			}
			g_watch = left - a_delta;
		}

		// the attacker's last correction, a little every frame; his height stays his own (the ground carries him)
		void UpdateGlide(float a_delta)
		{
			const std::scoped_lock lock(g_glideLock);
			if (!g_glide) {
				return;
			}
			const auto actor = g_glide->actor.get();
			if (!actor || !actor->Is3DLoaded()) {
				g_glide.reset();
				return;
			}
			g_glide->time += a_delta;
			const float part = GlidePart(g_glide->time, g_glide->length);
			if (g_glide->dx != 0.0f || g_glide->dy != 0.0f) {
				actor->SetPosition({ g_glide->x + g_glide->dx * part, g_glide->y + g_glide->dy * part, actor->GetPositionZ() }, true);
			}
			actor->SetHeading(g_glide->heading + g_glide->turn * part);
			if (part >= 1.0f) {
				g_glide.reset();
			}
		}

		// how fast she really goes (world, units a second): pushing against somebody plays the walk but gets her nowhere
		std::atomic<float> g_speedX{ 0.0f };
		std::atomic<float> g_speedY{ 0.0f };
		RE::NiPoint3       g_last;

		void UpdateSpeed(const RE::PlayerCharacter* a_player, float a_delta)
		{
			const auto at = a_player->GetPosition();
			const auto moved = at - g_last;
			g_last = at;
			if (a_delta <= 0.0f || std::hypot(moved.x, moved.y) > 100.0f) {  // paused, or moved by a door or a script
				return;
			}
			const float share = std::min(1.0f, a_delta / 0.1f);
			g_speedX = g_speedX + (moved.x / a_delta - g_speedX) * share;
			g_speedY = g_speedY + (moved.y / a_delta - g_speedY) * share;
		}

		Offset Velocity(const RE::Actor* a_player) { return ToLocal(g_speedX, g_speedY, a_player->GetAngleZ()); }

		Offset From(const RE::Actor* a_actor, const RE::Actor* a_target)
		{
			return ToLocal(a_actor->GetPositionX() - a_target->GetPositionX(), a_actor->GetPositionY() - a_target->GetPositionY(),
				a_target->GetAngleZ());
		}

		struct UpdateHook
		{
			static void thunk(RE::PlayerCharacter* a_player, float a_delta)
			{
				func(a_player, a_delta);
				UpdateSpeed(a_player, a_delta);
				UpdateWatch(a_player, a_delta);
				UpdateFlinch(a_player, a_delta);
				UpdateGlide(a_delta);
			}
			static inline REL::Relocation<decltype(thunk)> func;
			static constexpr std::size_t idx{ 0xAD };
		};
	}

	void Load()
	{
		REL::Relocation<std::uintptr_t> vtbl{ RE::VTABLE_PlayerCharacter[0] };
		UpdateHook::func = vtbl.write_vfunc(UpdateHook::idx, UpdateHook::thunk);
		logger::info("slap reaction: ready");
	}

	void Reset()
	{
		g_flinchAsked = false;
		g_watch = 0.0f;
		EndFlinch();
		const std::scoped_lock lock(g_glideLock);
		g_glide.reset();
	}

	bool IsPlayerMoving()
	{
		const auto* player = RE::PlayerCharacter::GetSingleton();
		float       speed = 0.0f;
		return WantsToMove() || (player && player->GetGraphVariableFloat("Speed", speed) && speed > 5.0f);
	}

	bool IsPlayerKnockedDown()
	{
		auto* player = RE::PlayerCharacter::GetSingleton();
		return player && player->AsActorState()->GetKnockState() != RE::KNOCK_STATE_ENUM::kNormal;
	}

	void Flinch() { g_flinchAsked = true; }

	void WatchReaction(float a_seconds) { g_watch = std::clamp(a_seconds, 0.0f, 5.0f); }

	std::vector<float> Route(RE::Actor* a_speaker, bool a_front)
	{
		const auto* player = RE::PlayerCharacter::GetSingleton();
		if (!a_speaker || !player) {
			return { 0.0f, 0.0f, 0.0f, 99999.0f };
		}
		const auto at = From(a_speaker, player);
		const auto next = NextStep(at, a_front ? kFrontSpot : kSpot);
		const auto place = (a_front ? WhereFront : Where)(at, a_speaker->GetPositionZ() - player->GetPositionZ(), Velocity(player));
		return { static_cast<float>(place), next.side, next.front, Length(at) };
	}

	bool IsPassing(RE::Actor* a_speaker, float a_reach)
	{
		const auto* player = RE::PlayerCharacter::GetSingleton();
		return a_speaker && player && Passing(From(a_speaker, player), Velocity(player), a_reach);
	}

	float GlideTo(RE::Actor* a_speaker, bool a_toSpot, bool a_front)
	{
		const auto* player = RE::PlayerCharacter::GetSingleton();
		if (!a_speaker || !player) {
			return 0.0f;
		}
		Glide glide;
		glide.actor = a_speaker->CreateRefHandle();
		glide.x = a_speaker->GetPositionX();
		glide.y = a_speaker->GetPositionY();
		glide.heading = a_speaker->GetAngleZ();
		if (a_toSpot) {
			const auto spot = ToWorld(a_front ? kFrontSpot : kSpot, player->GetAngleZ());
			glide.dx = player->GetPositionX() + spot.side - glide.x;
			glide.dy = player->GetPositionY() + spot.front - glide.y;
			glide.turn = Wrap(player->GetAngleZ() + (a_front ? kPi : 0.0f) - glide.heading);
		} else {
			glide.turn = Wrap(std::atan2(player->GetPositionX() - glide.x, player->GetPositionY() - glide.y) - glide.heading);
		}
		const float distance = std::hypot(glide.dx, glide.dy);
		const float length = GlideLength(distance, glide.turn, a_toSpot ? kGlideTurn : kQuickTurn);
		glide.length = length;
		logger::info("slap: {:08X} {} {:.0f} units, {:.0f} degrees in {:.2f} s", a_speaker->GetFormID(),
			a_toSpot ? (a_front ? "on the front spot, last correction" : "on the spot, last correction") : "from where he is, turns", distance, glide.turn * 180.0f / kPi, length);
		const std::scoped_lock lock(g_glideLock);
		g_glide = glide;
		return length;
	}
}
