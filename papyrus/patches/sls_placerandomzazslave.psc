Scriptname SLS_PlaceRandomZazSlave extends ObjectReference  

Actor MySlave
Form MyFace ; the entry of the face list my slave wears, reserved in _SLS_KennelFaces

Event OnLoad()
	If Init.ZazInstalled && !Populated
		If !TownMustBeEnslaved || !IsFree()
			Populated = true
			MySlave = PlaceSlave()
			MySlave.AddToFaction(_SLS_KennelSlave)
			MySlave.MoveTo(Self)
		EndIf
		If MySlave
			Utility.Wait(1.5)
			;Debug.Messagebox("Doing it")
			Sexlab.AddCum(MySlave, Vaginal = Utility.RandomInt(0,1) as Bool, Oral = Utility.RandomInt(0,1) as Bool, Anal = Utility.RandomInt(0,1) as Bool)
			
			
			
			
			;/
			Int i = Utility.RandomInt(1,1) ; Leave this at 1 for now as tats don't display on zbfSlaveFemale for some reason
			While i > 0
				i -= 1
				RapeTats.AddRapeTat(MySlave)
			EndWhile
			/;
			;Utility.Wait(1.0)

			Sexlab.AddCum(MySlave, Vaginal = Utility.RandomInt(0,1) as Bool, Oral = Utility.RandomInt(0,1) as Bool, Anal = Utility.RandomInt(0,1) as Bool)
			Devious.EquipRandomDdsEx(MySlave, Utility.RandomInt(StorageUtil.GetIntValue(Menu, "KennelSlaveDeviceCountMin", Missing = 2), StorageUtil.GetIntValue(Menu, "KennelSlaveDeviceCountMax", Missing = 6)), AllowHead = false, AllowHands = false)

			If Utility.RandomInt(0, 100) > 0
				Fhu.InflateTo(MySlave, Hole = Utility.RandomInt(1, 2), time = 0.01, targetLevel = Utility.RandomFloat(1.0, 6.0))
			EndIf
			;MySlave.SetExpressionOverride(aiMood = 13, aiStrength = 100)
		EndIf
	EndIf
EndEvent

Event OnUnload()
	If MySlave
		MySlave.Disable()
		MySlave.DeleteWhenAble()
		MySlave = None
		ReleaseFace()
		Populated = false
	EndIf
EndEvent

Actor Function PlaceSlave()
	; Her outfit is ZaZ's random wrist binds + gag + blindfold: empty it on the base, so she never spawns bound
	Init.RandomZazSlave.SetOutfit(Game.GetFormFromFile(0x05DE50, "SL Survival.esp") as Outfit) ; _SLS_DummyOutfit

	; The markers load together and all roll one shared list: one marker at a time
	Int Tries = 0
	While StorageUtil.AdjustIntValue(None, "_SLS_KennelSpawnLock", 1) != 1 && Tries < 50
		StorageUtil.AdjustIntValue(None, "_SLS_KennelSpawnLock", -1)
		Utility.WaitMenuMode(0.1)
		Tries += 1
	EndWhile

	ReleaseFace()
	LeveledActor Faces = Game.GetFormFromFile(0x00A6E2, "ZaZAnimationPack.esm") as LeveledActor ; zbfLCharUniqueFemale
	Int Count = Faces.GetNumForms()
	Int Pick = PickFreeFace(Faces, Count)
	Int[] Levels
	Int i = 0
	If Pick >= 0
		MyFace = Faces.GetNthForm(Pick)
		StorageUtil.FormListAdd(None, "_SLS_KennelFaces", MyFace)
		; The list gives the entries of the highest level that is not above the actor's: make that my pick alone.
		; Levels stay ascending, as the engine expects them
		Levels = Utility.CreateIntArray(Count)
		While i < Count
			Levels[i] = Faces.GetNthLevel(i)
			If i < Pick
				Faces.SetNthLevel(i, 0)
			ElseIf i == Pick
				Faces.SetNthLevel(i, 1)
			Else
				Faces.SetNthLevel(i, 30000)
			EndIf
			i += 1
		EndWhile
	EndIf

	Actor Slave = Self.PlaceActorAtMe(Init.RandomZazSlave)

	If Pick >= 0
		i = 0
		While i < Count
			Faces.SetNthLevel(i, Levels[i])
			i += 1
		EndWhile
	EndIf
	StorageUtil.AdjustIntValue(None, "_SLS_KennelSpawnLock", -1)

	ActorBase SlaveBase = Slave.GetLeveledActorBase()
	Debug.Trace("_SLS_: Kennel slave " + Slave + ": picked face " + MyFace + ", got " + SlaveBase.GetTemplate() + ", outfit " + SlaveBase.GetOutfit() + ", waited " + Tries)
	Return Slave
EndFunction

Int Function PickFreeFace(LeveledActor Faces, Int Count)
	; Random entry whose face no other slave wears. More slaves than faces: -1, the list rolls as usual
	Int Free = 0
	Int Pick = -1
	Int i = 0
	While i < Count
		If StorageUtil.FormListFind(None, "_SLS_KennelFaces", Faces.GetNthForm(i)) < 0
			Free += 1
			If Utility.RandomInt(1, Free) == 1
				Pick = i
			EndIf
		EndIf
		i += 1
	EndWhile
	Return Pick
EndFunction

Function ReleaseFace()
	If MyFace
		StorageUtil.FormListRemove(None, "_SLS_KennelFaces", MyFace)
		MyFace = None
	EndIf
EndFunction

Bool Function IsFree()
	If Init.SlvrunRelInstalled
		If MyLocation == "Whiterun"
			Return Slaverun.IsFreeTownWhiterun()
		ElseIf MyLocation == "Solitude"
			Return Slaverun.IsFreeTownSolitude()
		ElseIf MyLocation == "Markarth"
			Return Slaverun.IsFreeTownMarkarth()
		ElseIf MyLocation == "Windhelm"
			Return Slaverun.IsFreeTownWindhelm()
		ElseIf MyLocation == "Riften"
			Return Slaverun.IsFreeTownRiften()
		EndIf
	Else
		Return true
	EndIf
EndFunction

_SLS_InterfaceRapeTats Property RapeTats Auto

SexlabFramework Property Sexlab Auto

Faction Property _SLS_KennelSlave Auto

_SLS_InterfaceFhu Property Fhu Auto
_SLS_InterfaceDevious Property Devious Auto
_SLS_InterfaceSlaverun Property Slaverun Auto
SLS_Init Property Init Auto
SLS_Mcm Property Menu Auto

String Property MyLocation Auto
Bool Property TownMustBeEnslaved Auto
Bool Populated = false
