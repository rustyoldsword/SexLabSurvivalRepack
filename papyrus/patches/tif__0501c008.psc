;BEGIN FRAGMENT CODE - Do not edit anything between this and the end comment
;NEXT FRAGMENT INDEX 2
Scriptname TIF__0501C008 Extends TopicInfo Hidden

;BEGIN FRAGMENT Fragment_1
Function Fragment_1(ObjectReference akSpeakerRef)
Actor akSpeaker = akSpeakerRef as Actor
;BEGIN CODE
; shame tasks (SL Survival - Revision Tweaks.esp, 2026-12-30): decided first, it is the quick part
_SLSRT_Shame Shame = Game.GetFormFromFile(0x000882, "SL Survival - Revision Tweaks.esp") as _SLSRT_Shame
If Shame
	Shame.Prepare(akSpeaker)
EndIf
Main.UpdateBeggingDialogFactors(akSpeaker)
;END CODE
EndFunction
;END FRAGMENT

;END FRAGMENT CODE - Do not edit anything between this and the begin comment

SLS_Main Property Main Auto
