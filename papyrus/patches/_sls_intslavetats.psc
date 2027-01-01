Scriptname _SLS_IntSlavetats Hidden

Int Function GetAvailableSlots(Actor akTarget, String Area) Global
	Return SlaveTats._available_slot(akTarget, Area)
EndFunction

; --- Integration patch: SLS overlays through SlaveTats (pack "SL Survival - SlaveTats Pack") ---------------------
Bool Function AddTattoo(Actor akTarget, String Section, String Name, Float Alpha) Global
	Return SlaveTats.simple_add_tattoo(akTarget, Section, Name, 0, true, true, Alpha)
EndFunction

Bool Function RemoveTattoo(Actor akTarget, String Section, String Name) Global
	Return SlaveTats.simple_remove_tattoo(akTarget, Section, Name, true, true)
EndFunction

Bool Function HasTattoo(Actor akTarget, String Section, String Name) Global
	Int Template = JMap.object()
	JMap.setStr(Template, "section", Section)
	JMap.setStr(Template, "name", Name)
	Int Matches = JArray.object()
	SlaveTats.query_applied_tattoos(akTarget, Template, Matches)
	Return JArray.count(Matches) > 0
EndFunction

; overlay slot SlaveTats gave an applied tattoo, -1 if it is not on. Two entries may share a texture: ask by name, not by file
Int Function GetTattooSlot(Actor akTarget, String Section, String Name) Global
	Int Template = JMap.object()
	JMap.setStr(Template, "section", Section)
	JMap.setStr(Template, "name", Name)
	Int Matches = JArray.object()
	SlaveTats.query_applied_tattoos(akTarget, Template, Matches)
	If JArray.count(Matches) == 0
		Return -1
	EndIf
	Return JMap.getInt(JArray.getObj(Matches, 0), "slot", -1)
EndFunction

; 2026-12-30: SlaveTatsNG reads the tattoo packs once and then lives on its cache (in the save and in slavetats_cache.json), so
; an entry added by a mod update stays unknown. Unknown here: drop both caches, the next query builds them anew.
Bool Function EnsureKnown(String Section, String Name) Global
	If IsKnown(Section, Name)
		Return true
	EndIf
	Debug.Trace("_SLS_: SlaveTats does not know " + Section + " / " + Name + ", rebuilding its cache")
	JContainers.removeFileAtPath("Data/slavetats_cache.json")
	JDB.solveObjSetter(".SlaveTatsNG.cache", 0)
	Return IsKnown(Section, Name)
EndFunction

Bool Function IsKnown(String Section, String Name) Global
	Int Template = JMap.object()
	JMap.setStr(Template, "section", Section)
	JMap.setStr(Template, "name", Name)
	Int Matches = JArray.object()
	SlaveTats.query_available_tattoos(Template, Matches)
	Return JArray.count(Matches) > 0
EndFunction

Int Function CountFreeSlots(Actor akTarget, String Area) Global
	Int Count = 0
	Int i = SlaveTats.SLOTS(Area)
	While i > 0
		i -= 1
		If SlaveTats.get_applied_tattoo_in_slot(akTarget, Area, i) == 0
			Count += 1
		EndIf
	EndWhile
	Return Count
EndFunction
