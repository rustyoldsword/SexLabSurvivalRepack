;BEGIN FRAGMENT CODE - Do not edit anything between this and the end comment
;NEXT FRAGMENT INDEX 1
Scriptname TIF__0703E57A Extends TopicInfo Hidden

;BEGIN FRAGMENT Fragment_0
Function Fragment_0(ObjectReference akSpeakerRef)
Actor akSpeaker = akSpeakerRef as Actor
;BEGIN CODE
If _SLS_SlapAnim.SlapFromLine(akSpeaker, PlayerRef, 3.0) ; integration patch: a real slap clip; he has to get to her side first
	Debug.Notification(akSpeaker.GetBaseObject().GetName() + " slaps your ass hard as you walk by")
	(Game.GetFormFromFile(0x0F37A1, "SL Survival.esp") as _SLS_Trauma).AddSpankTrauma(PlayerRef) ; integration patch: leave a mark
	(Game.GetFormFromFile(0x07EF9A, "SL Survival.esp") as _SLS_InterfaceDeviousFollowers).DecResistWithSeverity(Amount = 1.0, DoNotify = true, Severity = "0")
EndIf
;END CODE
EndFunction
;END FRAGMENT

;END FRAGMENT CODE - Do not edit anything between this and the begin comment

Sound Property _SLS_AssSlapMarker Auto
Actor Property PlayerRef Auto
Sound Property _SLS_AssSlapGruntMarker Auto
SLS_Init Property Init Auto
