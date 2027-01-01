;BEGIN FRAGMENT CODE - Do not edit anything between this and the end comment
;NEXT FRAGMENT INDEX 3
Scriptname TIF__050201A0 Extends TopicInfo Hidden

;BEGIN FRAGMENT Fragment_2
Function Fragment_2(ObjectReference akSpeakerRef)
Actor akSpeaker = akSpeakerRef as Actor
;BEGIN CODE
Utility.Wait(3.0)
Actor Player = Game.GetPlayer() ; integration patch: the PlayerRef property is not filled on this INFO, so sounds and the mark went to None
Int Ticks = 0
While UI.IsMenuOpen("Dialogue Menu") && Ticks < 100 ; integration patch: he can walk around her only when the talk is over
	Utility.Wait(0.1)
	Ticks += 1
EndWhile
If _SLS_SlapAnim.SlapFromLine(akSpeaker, Player, 4.0) ; integration patch: a real slap clip
	(Game.GetFormFromFile(0x0F37A1, "SL Survival.esp") as _SLS_Trauma).AddSpankTrauma(Player) ; integration patch: leave a mark
EndIf
;END CODE
EndFunction
;END FRAGMENT

;END FRAGMENT CODE - Do not edit anything between this and the begin comment

Sound Property _SLS_AssSlapMarker Auto
Sound Property _SLS_AssSlapGruntMarker Auto
Actor Property PlayerRef Auto
