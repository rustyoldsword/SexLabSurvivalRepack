"""2026-12-24, owner request: kennel slaves must not be twins and wear decorative devices only.

Rebuilds src\\sls_placerandomzazslave.psc from the untouched 0.716 source (sls_repo). Rerunnable.
Causes fixed here:
 - every marker rolled its face on its own from ZaZ's leveled list, so two of three slaves often got the same one;
 - zbfSlaveUniqueFemale starts in ZaZ's zbfOutfitBound: random wrist binds, gag and blindfold, before any DD.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = 'sls_placerandomzazslave.psc'
s = open(os.path.join(ROOT, 'sls_repo', 'scripts', 'source', NAME), encoding='ascii', newline='').read()
assert '\r\n' in s
s = s.replace('\r\n', '\n')


def sub(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old)
    s = s.replace(old, new)


sub('''Actor MySlave

''', '''Actor MySlave
Form MyFace ; the entry of the face list my slave wears, reserved in _SLS_KennelFaces

''')
sub('''		If TownMustBeEnslaved
			If !IsFree()
				Populated = true
				MySlave = Self.PlaceActorAtMe(Init.RandomZazSlave)
				MySlave.AddToFaction(_SLS_KennelSlave)
				MySlave.MoveTo(Self)
			EndIf
		Else
			Populated = true
			MySlave = Self.PlaceActorAtMe(Init.RandomZazSlave)
			MySlave.AddToFaction(_SLS_KennelSlave)
			MySlave.MoveTo(Self)
		EndIf
''', '''		If !TownMustBeEnslaved || !IsFree()
			Populated = true
			MySlave = PlaceSlave()
			MySlave.AddToFaction(_SLS_KennelSlave)
			MySlave.MoveTo(Self)
		EndIf
''')
sub('Devious.EquipRandomDds(MySlave, Utility.RandomInt(StorageUtil.GetIntValue(Menu, "KennelSlaveDeviceCountMin", Missing = 2), '
    'StorageUtil.GetIntValue(Menu, "KennelSlaveDeviceCountMax", Missing = 6)))',
    'Devious.EquipRandomDdsEx(MySlave, Utility.RandomInt(StorageUtil.GetIntValue(Menu, "KennelSlaveDeviceCountMin", Missing = 2), '
    'StorageUtil.GetIntValue(Menu, "KennelSlaveDeviceCountMax", Missing = 6)), AllowHead = false, AllowHands = false)')
sub('''		MySlave.DeleteWhenAble()
		Populated = false
	EndIf
EndEvent
''', '''		MySlave.DeleteWhenAble()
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
''')
open(os.path.join(ROOT, 'src', NAME), 'w', encoding='ascii', newline='').write(s.replace('\n', '\r\n'))
print('ok', NAME)
