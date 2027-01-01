Scriptname _SLS_SlapAnim Hidden
{Integration patch: the slap an NPC gives the player, shared by the two "ass slap" dialogue fragments.}

; IdleTake (the stock animation) is the "take an item" gesture: it peaks about 1.8 s after the sound and does not show
; at all on seated actors. SLS_SlapAttacker / SLS_SlapVictim are a real slap pair: 2 s, they end by themselves, the
; palm lands at about 0.35 s. The attacker stands 54 left and 27 behind the victim, both facing the same way.
; A slap must never get in the way of a moving player (owner, 2026-12-22): then only her upper body jerks.
; The attacker must never jump to that spot (owner, 2026-12-24): RunUpAndSlap brings him there on his own feet, and here
; only a step's worth is left. Anywhere else he slaps from where he stands.
; abFront (2026-12-30): the slap on the breasts. He stands in front of her and faces her, his palm crosses at chest height
; 0.5 s in; she has no clip of her own for it, only the jerk of the upper body.
Function Slap(Actor akSpeaker, Actor akTarget, Sound akSlap, Sound akGrunt, Bool abFront = false) Global
	If !CanSlap(akSpeaker)
		Debug.SendAnimationEvent(akSpeaker, "IdleTake")
		Utility.Wait(0.1)
	ElseIf abFront
		Float[] Front = SLSFW.SlapRouteFront(akSpeaker)
		Bool OnSpot = Front[0] as Int == 2 && akSpeaker.GetSitState() == 0 && !SLSFW.IsPlayerMoving()
		If OnSpot
			akSpeaker.SetDontMove(true)
		EndIf
		Float Rest = SLSFW.SlapGlideFront(akSpeaker, OnSpot) - 0.4
		If Rest > 0.0
			Utility.Wait(Rest)
		EndIf
		Debug.SendAnimationEvent(akSpeaker, "SLS_SlapAttacker")
		Utility.Wait(0.5)
		If OnSpot
			akSpeaker.SetDontMove(false)
		EndIf
		If !IsDriven(akTarget)
			SLSFW.SlapFlinch()
		EndIf
	Else
		Float[] Route = SLSFW.SlapRoute(akSpeaker)
		Bool Paired = Route[0] as Int == 2 && akSpeaker.GetSitState() == 0 && !SLSFW.IsPlayerMoving() && CanReact(akTarget)
		If Paired
			akSpeaker.SetDontMove(true)
		EndIf
		Float Left = SLSFW.SlapGlide(akSpeaker, Paired) - 0.3 ; the end of the glide goes unseen under the swing
		If Left > 0.0
			Utility.Wait(Left)
		EndIf
		If Paired
			Debug.SendAnimationEvent(akTarget, "SLS_SlapVictim")
			SLSFW.SlapWatchReaction(2.0)
		EndIf
		Debug.SendAnimationEvent(akSpeaker, "SLS_SlapAttacker")
		Utility.Wait(0.35)
		If Paired
			akSpeaker.SetDontMove(false)
		ElseIf !IsDriven(akTarget)
			SLSFW.SlapFlinch()
		EndIf
	EndIf
	akSlap.Play(akTarget)
	Utility.Wait(0.1)
	akGrunt.Play(akTarget)
EndFunction

; for the lines that come with a slap already (bump, beggar): she is slapped at once when she is walking past him, somebody
; who sits or cannot raise a hand keeps the small gesture, everybody else has to get to her side first. True when the slap
; happened. SlapPassing comes first: every other call here takes a frame, and she is running on.
Bool Function SlapFromLine(Actor akSpeaker, Actor akTarget, Float afTimeout, Bool abFront = false) Global
	If SLSFW.SlapPassing(akSpeaker, 200.0) || !CanSlap(akSpeaker)
		Slap(akSpeaker, akTarget, Game.GetFormFromFile(0x01CAF5, "SL Survival.esp") as Sound, Game.GetFormFromFile(0x01DB20, "SL Survival.esp") as Sound, abFront)
		Return true
	EndIf
	Return RunUpAndSlap(akSpeaker, akTarget, afTimeout, abFront)
EndFunction

; the speaker comes up to her and runs around her to her left side (SLSFW.SlapRoute gives the steps, never through her),
; waits if she was knocked down, and gives up after afTimeout seconds, plus 3 for the way round once he is close. A player
; who walks is slapped as soon as he is beside or behind her. True when the slap happened.
; abFront: the same way round, but to the spot in front of her, where he turns to face her.
Bool Function RunUpAndSlap(Actor akSpeaker, Actor akTarget, Float afTimeout, Bool abFront = false) Global
	If !akSpeaker || akSpeaker.IsDead() || !CanSlap(akSpeaker) || IsDriven(akTarget)
		Return false
	EndIf
	; one slap at a time; the real-time clock starts over with every game start, so a later stamp is an old one
	Float Now = Utility.GetCurrentRealTime()
	Float Until = StorageUtil.GetFloatValue(None, "_SLS_SlapUntil", 0.0)
	If Until > Now && Until < Now + 20.0
		Return false
	EndIf
	StorageUtil.SetFloatValue(None, "_SLS_SlapUntil", Now + afTimeout + 5.0)

	Utility.Wait(0.2) ; a fall that started this moment (_SLS_SteepFall.Trip) shows in the knock state a frame later
	Bool Walks = akSpeaker.GetSitState() == 0 ; the others lean on something: they slap from there
	Bool Reacts = Walks && CanReact(akTarget)
	Bool Following = false
	Bool Close = false
	Bool Ready = false
	Bool Down = false
	Int Place = 0
	Float SentX = 0.0
	Float SentY = 0.0
	Float Waited = 0.0
	Float Limit = afTimeout
	Float Facing = 0.0
	Float Heading = 0.0
	If abFront
		Heading = 180.0
	EndIf
	While !Ready && Waited < Limit && !akSpeaker.IsInCombat() && !akSpeaker.IsDead()
		Float[] Route
		If abFront
			Route = SLSFW.SlapRouteFront(akSpeaker)
		Else
			Route = SLSFW.SlapRoute(akSpeaker)
		EndIf
		Place = Route[0] as Int
		Down = SLSFW.IsPlayerKnockedDown()
		If !Walks
			Ready = !Down && Route[3] < 90.0
		ElseIf Place == 2 && !Down
			; he turns the way she faces while he stands there; half a second is enough, the glide does the rest
			Facing += 0.1
			Ready = Facing > 0.5 || !Reacts || Math.cos(akSpeaker.GetAngleZ() - akTarget.GetAngleZ() - Heading) > 0.5 || SLSFW.IsPlayerMoving()
		ElseIf Place == 1 && !Down
			Ready = !Reacts || SLSFW.IsPlayerMoving()
		EndIf
		If !Ready
			; a new step only when it moved; this limit and both radii stay under the 22 units that count as "on the spot", or he stops short
			If Walks && (!Following || Math.abs(Route[1] - SentX) + Math.abs(Route[2] - SentY) > 15.0)
				akSpeaker.KeepOffsetFromActor(akTarget, Route[1], Route[2], 0.0, afOffsetAngleZ = Heading, afCatchUpRadius = 15.0, afFollowRadius = 8.0)
				SentX = Route[1]
				SentY = Route[2]
				Following = true
			EndIf
			If !Close && !Down && Route[3] < 150.0
				Close = true
				Limit = Waited + 3.0
				If Limit < afTimeout
					Limit = afTimeout
				EndIf
			EndIf
			Utility.Wait(0.1)
			Waited += 0.1
		EndIf
	EndWhile
	If Following
		akSpeaker.ClearKeepOffsetFromActor()
	EndIf
	; out of time: beside or behind her is good enough, in front of her is not (abFront: the other way round)
	Ready = (Ready || (Place > 0 && !Down)) && !akSpeaker.IsInCombat() && !akSpeaker.IsDead() && !IsDriven(akTarget)
	If Ready
		Slap(akSpeaker, akTarget, Game.GetFormFromFile(0x01CAF5, "SL Survival.esp") as Sound, Game.GetFormFromFile(0x01DB20, "SL Survival.esp") as Sound, abFront)
	EndIf
	StorageUtil.SetFloatValue(None, "_SLS_SlapUntil", Utility.GetCurrentRealTime() + 2.0)
	Return Ready
EndFunction

; something else owns the body: a mount, water or a SexLab scene
Bool Function IsDriven(Actor akActor) Global
	If !akActor.Is3DLoaded() || akActor.IsOnMount() || akActor.IsSwimming()
		Return true
	EndIf
	Faction Animating = Game.GetFormFromFile(0x00E50F, "SexLab.esm") as Faction
	Return Animating && akActor.IsInFaction(Animating)
EndFunction

Bool Function CanSlap(Actor akSpeaker) Global
	If IsDriven(akSpeaker) || akSpeaker.IsWeaponDrawn()
		Return false
	EndIf
	; GetSitState is also 3 for actors leaning on a wall or a counter, and those can slap: only a low pelvis means seated
	If akSpeaker.GetSitState() != 0
		Float PelvisHeight = NetImmerse.GetNodeWorldPositionZ(akSpeaker, "NPC Pelvis [Pelv]", false) - akSpeaker.GetPositionZ()
		Return PelvisHeight > 55.0 * akSpeaker.GetScale()
	EndIf
	Return true
EndFunction

; the reaction holds the player for 2 s: only when she is free and nothing else drives her body (that she stands still is
; checked apart, it changes from one moment to the next)
Bool Function CanReact(Actor akTarget) Global
	If IsDriven(akTarget) || akTarget.IsWeaponDrawn() || akTarget.GetSitState() != 0 || akTarget.IsSneaking() || akTarget.GetCurrentScene() != None
		Return false
	EndIf
	If !Game.IsMovementControlsEnabled() || SLSFW.IsPlayerKnockedDown() ; bent over, tied up, in a scene of another mod
		Return false
	EndIf
	If Game.GetCameraState() == 0 ; first person: the clip would not be visible
		Return false
	EndIf
	Keyword Bound = Keyword.GetKeyword("zad_DeviousHeavyBondage") ; armbinder or yoke: the clip would open her arms
	If Bound && akTarget.WornHasKeyword(Bound)
		Return false
	EndIf
	If Game.IsPluginInstalled("BaboDialogue - Patches.esp") ; shared "an event mod owns the player" mask
		GlobalVariable SceneBusy = Game.GetFormFromFile(0x000800, "BaboDialogue - Patches.esp") as GlobalVariable
		If SceneBusy && SceneBusy.GetValueInt() != 0
			Return false
		EndIf
	EndIf
	Return true
EndFunction
