Scriptname _SLSRT_Shame extends Quest

; Shame tasks of the begging dialogue (SL Survival - Revision Tweaks.esp, 2026-12-30, plan work\SLS_integration\
; shame_tasks\TZ-RU.md). "Please, I need help" may cost her a task instead of sex: 1 = walk the market naked, 2 = beg a
; guard to spank her. The dialogue reads globals only, everything that changes them is here:
;   Offer: which task this speaker may ask for (set by Prepare, before SLS picks what the NPC wants)
;   Task / Stage: the running task; stage 1 = to do, 3 = spanked but the guard was not thanked yet, 2 = go back
;   GuardOk: a guard of the right place may be asked; Quiet: no child is near, so the lines may be said at all
; Aliases: 0 the NPC who gave the task, 1 the middle of the market, 2 the guard.
; Settings (console): _SLSRT_SH_EnableMarket, _EnableSpank, _Chance (%), _Gap (hours), _Watchers, _Hours.

String Property kPatch = "SL Survival - Revision Tweaks.esp" AutoReadOnly
Float Property kSpotRadius = 300.0 AutoReadOnly
Float Property kChildRadius = 1500.0 AutoReadOnly
Int Property kHoldSeconds = 4 AutoReadOnly

Int Property City = -1 Auto Hidden ; market task: index into the five market towns
Location Property Place Auto Hidden ; where a guard counts
Float Property Deadline = 0.0 Auto Hidden
Float Property NextOffer = 0.0 Auto Hidden
Int Property LastTask = 0 Auto Hidden
Bool Property Spot0 = false Auto Hidden
Bool Property Spot1 = false Auto Hidden
Bool Property Spot2 = false Auto Hidden
Int Property LastSpot = -1 Auto Hidden
Int Property Seen0 = 0 Auto Hidden ; seconds she was looked at, kept per spot (2026-12-30: they had to be in a row)
Int Property Seen1 = 0 Auto Hidden
Int Property Seen2 = 0 Auto Hidden
Bool Property Spanking = false Auto Hidden
Int Property SpankDone = 0 Auto Hidden ; slaps so far, kept when the guard breaks off
Int Property SpankTicks = 0 Auto Hidden ; updates since the running spanking last moved on
Float Property ThankUntil = 0.0 Auto Hidden
Location Property TalkPlace Auto Hidden ; people here remember the last task until TalkUntil
Float Property TalkUntil = 0.0 Auto Hidden
Int Property TalkTask = 0 Auto Hidden
Float Property NoticeAt = 0.0 Auto Hidden

GlobalVariable Function G(Int aiID)
	Return Game.GetFormFromFile(aiID, kPatch) as GlobalVariable
EndFunction
GlobalVariable Function Offer()
	Return G(0x00087C)
EndFunction
GlobalVariable Function Task()
	Return G(0x00087D)
EndFunction
GlobalVariable Function TaskStage()
	Return G(0x00087E)
EndFunction
GlobalVariable Function Want()
	Return G(0x00087F)
EndFunction
GlobalVariable Function GuardOk()
	Return G(0x000880)
EndFunction
GlobalVariable Function Quiet()
	Return G(0x000881)
EndFunction

ReferenceAlias Function A(Int aiID)
	Return GetAlias(aiID) as ReferenceAlias
EndFunction

SLS_Main Function Main()
	Return (Game.GetFormFromFile(0x000D64, "SL Survival.esp") as Quest).GetAlias(0) as SLS_Main
EndFunction

; ---------------------------------------------------------------- places

; Whiterun, Solitude, Riften, Markarth, Windhelm: the towns with a market; then Falkreath, Dawnstar, Morthal, Winterhold
Location Function Town(Int aiIndex)
	Int[] Ids = new Int[9]
	Ids[0] = 0x018A56
	Ids[1] = 0x018A5A
	Ids[2] = 0x018A58
	Ids[3] = 0x018A59
	Ids[4] = 0x018A57
	Ids[5] = 0x018A49
	Ids[6] = 0x018A50
	Ids[7] = 0x018A53
	Ids[8] = 0x018A51
	Return Game.GetFormFromFile(Ids[aiIndex], "Skyrim.esm") as Location
EndFunction

Int Function TownIndex(Actor akActor)
	Int i = 0
	While i < 9
		If akActor.IsInLocation(Town(i))
			Return i
		EndIf
		i += 1
	EndWhile
	Return -1
EndFunction

; vanilla persistent markers in the middle of each market
ObjectReference Function MarketMarker(Int aiCity)
	Int[] Ids = new Int[5]
	Ids[0] = 0x02BE1B
	Ids[1] = 0x085371
	Ids[2] = 0x01CDD6
	Ids[3] = 0x036F9D
	Ids[4] = 0x0E7BF8
	Return Game.GetFormFromFile(Ids[aiCity], "Skyrim.esm") as ObjectReference
EndFunction

; x, y of the three spots, at the stalls
Float[] Function Spots(Int aiCity)
	Float[] P = new Float[6]
	If aiCity == 0
		P[0] = 24829.0
		P[1] = -7463.0
		P[2] = 24984.0
		P[3] = -7072.0
		P[4] = 24572.0
		P[5] = -8284.0
	ElseIf aiCity == 1
		P[0] = -61200.0
		P[1] = 104535.0
		P[2] = -61161.0
		P[3] = 104923.0
		P[4] = -61605.0
		P[5] = 104463.0
	ElseIf aiCity == 2
		P[0] = 173700.0
		P[1] = -96701.0
		P[2] = 173700.0
		P[3] = -97337.0
		P[4] = 173106.0
		P[5] = -97322.0
	ElseIf aiCity == 3
		P[0] = -174142.0
		P[1] = 5827.0
		P[2] = -174412.0
		P[3] = 4912.0
		P[4] = -174597.0
		P[5] = 5163.0
	Else
		P[0] = 130793.0
		P[1] = 36455.0
		P[2] = 130807.0
		P[3] = 35749.0
		P[4] = 131398.0
		P[5] = 36134.0
	EndIf
	Return P
EndFunction

Float Function Hour()
	Float Now = Utility.GetCurrentGameTime()
	Return (Now - Math.Floor(Now)) * 24.0
EndFunction

; ---------------------------------------------------------------- people

; some child races have no Child flag (_FWNordRaceChild of Beeing Female), so the race name counts too
Bool Function IsKid(Actor akActor)
	Return akActor.IsChild() || StringUtil.Find(MiscUtil.GetActorRaceEditorID(akActor), "Child") >= 0
EndFunction

Bool Function IsAdult(Actor akActor)
	Return akActor && !IsKid(akActor) && akActor.HasKeywordString("ActorTypeNPC")
EndFunction

Bool Function ChildNear(Actor[] akPeople, Actor akPlayer)
	Int i = 0
	While i < akPeople.Length
		If akPeople[i] && IsKid(akPeople[i]) && akPeople[i].GetDistance(akPlayer) < kChildRadius
			Return true
		EndIf
		i += 1
	EndWhile
	Return false
EndFunction

Bool Function GuardFit(Actor akActor)
	Return akActor && akActor.IsGuard() && !IsKid(akActor) && !akActor.IsDead() && !akActor.IsInCombat() && akActor.GetSleepState() == 0 && !akActor.IsPlayerTeammate()
EndFunction

Bool Function Free(Actor akPlayer)
	If akPlayer.IsInCombat() || akPlayer.IsOnMount() || akPlayer.GetSleepState() != 0
		Return false
	EndIf
	Faction Animating = Game.GetFormFromFile(0x00E50F, "SexLab.esm") as Faction
	If Animating && akPlayer.IsInFaction(Animating)
		Return false
	EndIf
	If Game.IsPluginInstalled("BaboDialogue - Patches.esp") ; the shared "an event mod owns the player" mask
		GlobalVariable SceneBusy = Game.GetFormFromFile(0x000800, "BaboDialogue - Patches.esp") as GlobalVariable
		If SceneBusy && SceneBusy.GetValue() != 0.0
			Return false
		EndIf
	EndIf
	Return true
EndFunction

; ---------------------------------------------------------------- the offer

; TIF__0501C008 ("Please, I need help"), before SLS looks at the speaker
Function Prepare(Actor akSpeaker)
	Offer().SetValue(0.0)
	Actor Player = Game.GetPlayer()
	If !akSpeaker || Task().GetValueInt() != 0 || Utility.GetCurrentGameTime() < NextOffer
		Return
	EndIf
	If Utility.RandomFloat(0.0, 100.0) >= G(0x000878).GetValue()
		Return
	EndIf
	If !IsAdult(akSpeaker) || akSpeaker.IsGuard() || akSpeaker.IsPlayerTeammate() || Player.GetLeveledActorBase().GetSex() != 1 || !Free(Player)
		Return
	EndIf
	Faction Crime = akSpeaker.GetCrimeFaction()
	If Crime && Crime.GetCrimeGold() > 0
		Return
	EndIf
	Keyword Bound = Keyword.GetKeyword("zad_DeviousHeavyBondage")
	If Bound && Player.WornHasKeyword(Bound)
		Return
	EndIf
	If (Game.GetFormFromFile(0x0954E1, "Skyrim.esm") as Quest).IsRunning() ; CWSiege: the town is under attack
		Return
	EndIf
	Actor[] People = MiscUtil.ScanCellNPCs(Player, 4000.0)
	If ChildNear(People, Player)
		Return
	EndIf

	Int Where = TownIndex(Player)
	Bool CanMarket = G(0x000876).GetValueInt() != 0 && Where >= 0 && Where < 5 && Hour() >= 8.0 && Hour() < 17.0
	Bool CanSpank = G(0x000877).GetValueInt() != 0
	If CanSpank && Where < 0
		; a village: only with a guard in sight of the talk, and never in the wilds
		CanSpank = !Player.IsInInterior() && InVillage(Player) && AnyGuard(People)
	EndIf
	If CanMarket && CanSpank ; not the same task twice in a row
		If LastTask == 1
			CanMarket = false
		ElseIf LastTask == 2
			CanSpank = false
		Else
			CanMarket = Utility.RandomInt(0, 1) == 0
			CanSpank = !CanMarket
		EndIf
	EndIf
	If CanMarket
		Offer().SetValue(1.0)
	ElseIf CanSpank
		Offer().SetValue(2.0)
	EndIf
EndFunction

Bool Function InVillage(Actor akPlayer)
	Location Here = akPlayer.GetCurrentLocation()
	Return Here && (Here.HasKeywordString("LocTypeTown") || Here.HasKeywordString("LocTypeSettlement"))
EndFunction

Bool Function AnyGuard(Actor[] akPeople)
	Int i = 0
	While i < akPeople.Length
		If GuardFit(akPeople[i])
			Return true
		EndIf
		i += 1
	EndWhile
	Return false
EndFunction

; ---------------------------------------------------------------- dialogue fragments (_SLSRT_TIF_Shame)

Function Accept(Actor akSpeaker, Int aiTask)
	If Task().GetValueInt() != 0 || !akSpeaker
		Return
	EndIf
	Actor Player = Game.GetPlayer()
	Int Where = TownIndex(Player)
	If aiTask == 1 && (Where < 0 || Where > 4)
		Return
	EndIf
	City = -1
	If aiTask == 1
		City = Where
		A(1).ForceRefTo(MarketMarker(City))
	EndIf
	If Where >= 0
		Place = Town(Where)
	Else
		Place = Player.GetCurrentLocation()
	EndIf
	Spot0 = false
	Spot1 = false
	Spot2 = false
	LastSpot = -1
	Seen0 = 0
	Seen1 = 0
	Seen2 = 0
	Spanking = false
	SpankDone = 0
	SpankTicks = 0
	Offer().SetValue(0.0)
	Want().SetValue((Game.GetFormFromFile(0x000D64, "SL Survival.esp") as SLS_Init).PlayerWants)
	A(0).ForceRefTo(akSpeaker)
	Deadline = Utility.GetCurrentGameTime() + G(0x00087B).GetValue() / 24.0
	GuardOk().SetValue(0.0)
	Quiet().SetValue(1.0)
	Task().SetValue(aiTask)
	TaskStage().SetValue(1.0)
	HideObjectives()
	Show(10 * aiTask)
	If aiTask == 1
		Modesty(-1)
	EndIf
	RegisterForSingleUpdate(1.0)
EndFunction

; the guard agreed
Function Spank(Actor akGuard, Int aiCount)
	If Spanking || Task().GetValueInt() != 2 || TaskStage().GetValueInt() != 1 || !akGuard
		Return
	EndIf
	Actor Player = Game.GetPlayer()
	Spanking = true
	GuardOk().SetValue(0.0)
	A(2).ForceRefTo(akGuard)
	Topic Watching = Game.GetFormFromFile(SeeTopic(2), kPatch) as Topic
	Topic During = Game.GetFormFromFile(HitTopic(), kPatch) as Topic
	Int Need = aiCount
	If SpankDone >= Need
		Need = SpankDone + 1
	EndIf
	SpankTicks = 0
	Int Missed = 0
	Utility.Wait(1.0)
	While Spanking && SpankDone < Need && Missed < 2 && GuardFit(akGuard) && Free(Player) && Task().GetValueInt() == 2
		SpankTicks = 0
		If ChildNear(MiscUtil.ScanCellNPCs(Player, kChildRadius), Player)
			Notice("Not with children around.")
			Missed = 2
		ElseIf _SLS_SlapAnim.RunUpAndSlap(akGuard, Player, 8.0)
			SpankDone += 1
			Utility.Wait(1.0)
			If SpankDone == 2 || SpankDone == 5
				akGuard.Say(During)
			ElseIf SpankDone == 3
				SayOne(Watching, Player, None)
			EndIf
			Utility.Wait(1.6) ; RunUpAndSlap refuses another slap for 2 s
		Else
			Missed += 1
			Utility.Wait(2.5)
		EndIf
	EndWhile
	If !Spanking ; OnUpdate gave this one up, or the task is over
		Return
	EndIf
	Spanking = false
	If Task().GetValueInt() != 2
		Return
	EndIf
	If SpankDone >= Need
		ThankUntil = Utility.GetCurrentGameTime() + 0.125 ; three game hours
		TaskStage().SetValue(3.0)
		SetObjectiveDisplayed(20, false)
		Show(25)
	Else
		A(2).Clear()
		Debug.Notification("The guard broke off at " + SpankDone + " of " + Need + ". Ask a guard again.")
	EndIf
	RegisterForSingleUpdate(1.0)
EndFunction

Function Thanked()
	If Task().GetValueInt() == 2 && TaskStage().GetValueInt() == 3
		Fame()
		Finish()
	EndIf
EndFunction

Function Reward(Actor akSpeaker)
	If TaskStage().GetValueInt() != 2
		Return
	EndIf
	Int What = Want().GetValueInt()
	SLS_Main M = Main()
	EndTask(true)
	If M
		M.BegSuccess(What, M.Menu.BegQuantity)
	EndIf
EndFunction

; ---------------------------------------------------------------- running task

Event OnInit()
	RegisterForSingleUpdateGameTime(1.0)
EndEvent

Event OnUpdate()
	If Task().GetValueInt() == 0
		Return
	EndIf
	Actor Giver = A(0).GetActorReference()
	If !Giver || Giver.IsDead()
		Debug.Notification("There is nobody left to answer to.")
		EndTask(false)
		Return
	ElseIf Utility.GetCurrentGameTime() > Deadline && !Spanking && !UI.IsMenuOpen("Dialogue Menu")
		Debug.Notification("You took too long. The deal is off.")
		EndTask(false)
		Return
	EndIf
	If Spanking
		SpankTicks += 1 ; counts unpaused time only, one step of the spanking takes up to 20 s
		If SpankTicks > 20
			Spanking = false
			A(2).Clear()
		EndIf
	ElseIf TaskStage().GetValueInt() == 3
		Actor Guard = A(2).GetActorReference()
		If !Guard || Guard.IsDead() || Guard.IsDisabled() || (Utility.GetCurrentGameTime() > ThankUntil && !UI.IsMenuOpen("Dialogue Menu"))
			Debug.Notification("The guard is gone. It counts without the thanks.")
			Thanked()
		EndIf
	EndIf
	If !Spanking
		Tick()
	EndIf
	If Task().GetValueInt() != 0
		If Task().GetValueInt() == 1 && TaskStage().GetValueInt() == 1 && AtMarket()
			RegisterForSingleUpdate(1.0)
		Else
			RegisterForSingleUpdate(3.0)
		EndIf
	EndIf
EndEvent

Bool Function AtMarket()
	ObjectReference Marker = A(1).GetReference()
	Actor Player = Game.GetPlayer()
	Return Marker && !Player.IsInInterior() && Player.GetWorldSpace() == Marker.GetWorldSpace() && Player.GetDistance(Marker) < 2500.0
EndFunction

Function Tick()
	Actor Player = Game.GetPlayer()
	Actor[] People = MiscUtil.ScanCellNPCs(Player, kChildRadius)
	Bool Child = ChildNear(People, Player)
	Quiet().SetValue((!Child) as Int)
	Int Now = TaskStage().GetValueInt()
	If Child && !UI.IsMenuOpen("Dialogue Menu")
		Actor Giver = A(0).GetActorReference()
		Bool Talk = Giver && Now == 2 && Giver.GetDistance(Player) < 400.0
		If Task().GetValueInt() == 2 && Now != 2 && GuardClose(People, Player)
			Talk = true
		EndIf
		If Talk
			Notice("Not with children around. Wait until they are gone.")
		EndIf
	EndIf
	If Task().GetValueInt() == 2
		GuardOk().SetValue((Now == 1 && !Child && Free(Player) && Place && Player.IsInLocation(Place)) as Int)
	ElseIf Now == 1
		Walk(Player, People, Child)
	EndIf
EndFunction

Bool Function GuardClose(Actor[] akPeople, Actor akPlayer)
	Int i = 0
	While i < akPeople.Length
		If GuardFit(akPeople[i]) && akPeople[i].GetDistance(akPlayer) < 400.0
			Return true
		EndIf
		i += 1
	EndWhile
	Return false
EndFunction

Function Walk(Actor akPlayer, Actor[] akPeople, Bool abChild)
	Int Spot = -1
	If AtMarket()
		Spot = SpotAt(akPlayer)
	EndIf
	Bool Arrived = Spot != LastSpot
	LastSpot = Spot
	If !Free(akPlayer) || UI.IsMenuOpen("Dialogue Menu")
		Return
	ElseIf Spot < 0
		If AtMarket()
			If SpotAt(akPlayer, true) >= 0
				Notice("This part is done. Go on to the other stalls.")
			Else
				Notice("Closer to the stalls.")
			EndIf
		EndIf
		Return
	EndIf
	Int Eyes = Watchers(akPlayer, akPeople)
	If Hour() < 8.0 || Hour() >= 17.0
		Notice("The market is closed. Come back in daylight.")
	ElseIf abChild
		Notice("Not with children around. Wait until they are gone.")
	ElseIf !IsNaked(akPlayer)
		Notice("You have to be naked for this.")
	ElseIf IsCovering(akPlayer)
		Notice("No covering up.")
	ElseIf akPlayer.IsRunning() || akPlayer.IsSprinting() || akPlayer.IsSneaking()
		Notice("Slowly. Let them look.")
	ElseIf Eyes < G(0x00087A).GetValueInt()
		Notice("Not enough people are looking: " + Eyes + " of " + G(0x00087A).GetValueInt() + ".")
	Else
		Int Seen = AddSeen(Spot)
		If Seen == 1 || Arrived
			SayOne(Game.GetFormFromFile(SeeTopic(1), kPatch) as Topic, akPlayer, akPeople)
		EndIf
		If Seen >= kHoldSeconds
			SpotDone(Spot)
		EndIf
	EndIf
EndFunction

Int Function SpotAt(Actor akPlayer, Bool abDone = false)
	Float[] P = Spots(City)
	Float X = akPlayer.GetPositionX()
	Float Y = akPlayer.GetPositionY()
	Int Best = -1
	Float BestDistance = kSpotRadius
	Int i = 0
	While i < 3
		If SpotIsDone(i) == abDone
			Float DX = P[i * 2] - X
			Float DY = P[i * 2 + 1] - Y
			Float D = Math.sqrt(DX * DX + DY * DY)
			If D < BestDistance
				BestDistance = D
				Best = i
			EndIf
		EndIf
		i += 1
	EndWhile
	Return Best
EndFunction

Int Function AddSeen(Int aiSpot)
	If aiSpot == 0
		Seen0 += 1
		Return Seen0
	ElseIf aiSpot == 1
		Seen1 += 1
		Return Seen1
	EndIf
	Seen2 += 1
	Return Seen2
EndFunction

Bool Function SpotIsDone(Int aiSpot)
	Return (aiSpot == 0 && Spot0) || (aiSpot == 1 && Spot1) || (aiSpot == 2 && Spot2)
EndFunction

Function SpotDone(Int aiSpot)
	If aiSpot == 0
		Spot0 = true
	ElseIf aiSpot == 1
		Spot1 = true
	Else
		Spot2 = true
	EndIf
	Int Total = Spot0 as Int + Spot1 as Int + Spot2 as Int
	Debug.Notification("They had a good look at you: " + Total + " of 3 parts of the market.")
	If Total == 3
		Fame()
		Finish()
	EndIf
EndFunction

; AND knows see-through and revealing armor: it keeps her in all its factions, the rank is the verdict (1 yes, 0 no)
Bool Function IsNaked(Actor akPlayer)
	If Game.IsPluginInstalled("Advanced Nudity Detection.esp")
		Return Rank(akPlayer, 0x000831) || (Rank(akPlayer, 0x000832) && Rank(akPlayer, 0x000833))
	EndIf
	Return !akPlayer.GetWornForm(0x00000004)
EndFunction

Bool Function Rank(Actor akPlayer, Int aiID)
	Return akPlayer.GetFactionRank(Game.GetFormFromFile(aiID, "Advanced Nudity Detection.esp") as Faction) >= 1
EndFunction

Bool Function IsCovering(Actor akPlayer)
	If !Game.IsPluginInstalled("ModestyToggle.esp")
		Return false
	EndIf
	Return akPlayer.IsInFaction(Game.GetFormFromFile(0x000900, "ModestyToggle.esp") as Faction) || akPlayer.IsInFaction(Game.GetFormFromFile(0x000901, "ModestyToggle.esp") as Faction)
EndFunction

; Modesty Toggle: -1 = her hands stay down, 0 = its own default again
Function Modesty(Int aiState)
	Int Handle = ModEvent.Create("ModestyToggle_SetModesty")
	If Handle
		ModEvent.PushForm(Handle, Game.GetPlayer())
		ModEvent.PushInt(Handle, aiState)
		ModEvent.PushInt(Handle, aiState)
		ModEvent.Send(Handle)
	EndIf
EndFunction

Int Function Watchers(Actor akPlayer, Actor[] akPeople)
	Int Count = 0
	Int i = 0
	While i < akPeople.Length
		Actor Who = akPeople[i]
		If Who && Who != akPlayer && IsAdult(Who) && Who.GetSleepState() == 0 && Who.HasLOS(akPlayer)
			Count += 1
		EndIf
		i += 1
	EndWhile
	Return Count
EndFunction

; the nearest adult who sees her says a line of the topic
Function SayOne(Topic akTopic, Actor akPlayer, Actor[] akPeople)
	If !akTopic
		Return
	EndIf
	Actor[] People = akPeople
	If !People
		People = MiscUtil.ScanCellNPCs(akPlayer, kChildRadius)
	EndIf
	Actor Best = None
	Float BestDistance = 900.0
	Int i = 0
	While i < People.Length
		Actor Who = People[i]
		If Who && Who != akPlayer && IsAdult(Who) && !Who.IsGuard() && !Who.IsPlayerTeammate() && !Who.IsInCombat() && Who.GetSleepState() == 0
			Float D = Who.GetDistance(akPlayer)
			If D < BestDistance && Who.HasLOS(akPlayer)
				Best = Who
				BestDistance = D
			EndIf
		EndIf
		i += 1
	EndWhile
	If Best
		Best.Say(akTopic)
	EndIf
EndFunction

Function Notice(String asText)
	Float Now = Utility.GetCurrentRealTime()
	If Now < NoticeAt || Now - NoticeAt > 8.0 ; the real-time clock starts over with every game start
		NoticeAt = Now
		Debug.Notification(asText)
	EndIf
EndFunction

Function Fame()
	(Game.GetFormFromFile(0x0840A1, "SL Survival.esp") as _SLS_InterfaceSlsf).IncreaseSexFame("Slut", 5)
EndFunction

Function Show(Int aiObjective)
	SetObjectiveCompleted(aiObjective, false)
	SetObjectiveDisplayed(aiObjective, true, true)
EndFunction

Function HideObjectives()
	SetObjectiveDisplayed(10, false)
	SetObjectiveDisplayed(20, false)
	SetObjectiveDisplayed(25, false)
	SetObjectiveDisplayed(30, false)
EndFunction

Function Finish()
	TaskStage().SetValue(2.0)
	Deadline = Utility.GetCurrentGameTime() + 3.0
	GuardOk().SetValue(0.0)
	If Task().GetValueInt() == 1
		Modesty(0)
	EndIf
	HideObjectives()
	Show(30)
EndFunction

; every way out of a task ends here; running it twice changes nothing
Function EndTask(Bool abDone)
	Int Which = Task().GetValueInt()
	If Which == 0
		Return
	EndIf
	If Which == 1 && TaskStage().GetValueInt() == 1
		Modesty(0)
	EndIf
	Task().SetValue(0.0)
	TaskStage().SetValue(0.0)
	Offer().SetValue(0.0)
	GuardOk().SetValue(0.0)
	Spanking = false
	UnregisterForUpdate()
	HideObjectives()
	Float Now = Utility.GetCurrentGameTime()
	LastTask = Which
	NextOffer = Now + G(0x000879).GetValue() / 24.0
	If abDone
		TalkTask = Which
		TalkPlace = Place
		TalkUntil = Now + 1.5
	EndIf
	A(0).Clear()
	A(1).Clear()
	A(2).Clear()
EndFunction

; ---------------------------------------------------------------- afterwards: once an hour somebody may remember it

Event OnUpdateGameTime()
	RegisterForSingleUpdateGameTime(1.0)
	If Task().GetValueInt() != 0
		RegisterForSingleUpdate(1.0) ; picks the task up again if its own updates ever stopped
	EndIf
	Actor Player = Game.GetPlayer()
	If TalkTask == 0 || Utility.GetCurrentGameTime() > TalkUntil
		TalkTask = 0
		Return
	EndIf
	If !TalkPlace || !Player.IsInLocation(TalkPlace) || !Free(Player) || UI.IsMenuOpen("Dialogue Menu") || Utility.RandomInt(0, 1) == 0
		Return
	EndIf
	Actor[] People = MiscUtil.ScanCellNPCs(Player, kChildRadius)
	If ChildNear(People, Player)
		Return
	EndIf
	Topic Later = Game.GetFormFromFile(LaterTopic(TalkTask), kPatch) as Topic
	If TalkTask == 1
		SayOne(Later, Player, People)
		Return
	EndIf
	Int i = 0
	While i < People.Length
		If GuardFit(People[i]) && People[i].GetDistance(Player) < 900.0 && People[i].HasLOS(Player)
			People[i].Say(Later)
			Return
		EndIf
		i += 1
	EndWhile
EndEvent

; topics said out of a conversation; the ids are checked by tools\gen_shame.py
Int Function SeeTopic(Int aiTask)
	If aiTask == 1
		Return 0x000883
	EndIf
	Return 0x000884
EndFunction
Int Function HitTopic()
	Return 0x000885
EndFunction
Int Function LaterTopic(Int aiTask)
	If aiTask == 1
		Return 0x000886
	EndIf
	Return 0x000887
EndFunction
