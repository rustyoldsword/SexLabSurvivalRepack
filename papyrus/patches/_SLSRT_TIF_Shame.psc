;BEGIN FRAGMENT CODE - Do not edit anything between this and the end comment
Scriptname _SLSRT_TIF_Shame Extends TopicInfo Hidden

;BEGIN FRAGMENT Fragment_0
Function Fragment_0(ObjectReference akSpeakerRef)
Actor akSpeaker = akSpeakerRef as Actor
;BEGIN CODE
Do(akSpeaker)
;END CODE
EndFunction
;END FRAGMENT

;END FRAGMENT CODE - Do not edit anything between this and the begin comment

; Shame tasks (SL Survival - Revision Tweaks.esp). Choice: 1 / 2 = she takes the market / the spanking task,
; 4 / 6 / 8 = the guard agreed to that many slaps, 10 = she thanked him, 11 = the reward.
Function Do(Actor akSpeaker)
	_SLSRT_Shame Shame = Game.GetFormFromFile(0x000882, "SL Survival - Revision Tweaks.esp") as _SLSRT_Shame
	If !Shame
		Return
	EndIf
	If Choice == 1 || Choice == 2
		Shame.Accept(akSpeaker, Choice)
	ElseIf Choice == 10
		Shame.Thanked()
	ElseIf Choice == 11
		Shame.Reward(akSpeaker)
	ElseIf Choice >= 4
		Shame.Spank(akSpeaker, Choice)
	EndIf
EndFunction

Int Property Choice Auto
