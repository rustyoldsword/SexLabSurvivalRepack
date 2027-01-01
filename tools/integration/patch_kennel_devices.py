"""2026-12-24, owner request: decorative devices only on the kennel slaves, nothing on the player's head in the kennel.

Rebuilds src\\_sls_interfacedevious.psc from the untouched 0.716 source (sls_repo). Rerunnable.
EquipRandomDds keeps its signature: about twenty compiled dialogue fragments call it with two arguments.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = '_sls_interfacedevious.psc'
s = open(os.path.join(ROOT, 'sls_repo', 'scripts', 'source', NAME), encoding='ascii', newline='').read()
assert '\r\n' in s
s = s.replace('\r\n', '\n')


def sub(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old)
    s = s.replace(old, new)


# Installed state: the old body becomes EquipRandomDdsEx with two switches
sub('''	Function EquipRandomDds(Actor akActor, Int Quantity)
		String[] FreeSlots = new String[20]
''', '''	Function EquipRandomDds(Actor akActor, Int Quantity)
		; 2026-12-24: the kennel never puts anything on the player's head
		EquipRandomDdsEx(akActor, Quantity, AllowHead = !(akActor == PlayerRef && IsPlayerInKennel()), AllowHands = true)
	EndFunction

	Function EquipRandomDdsEx(Actor akActor, Int Quantity, Bool AllowHead, Bool AllowHands)
		; AllowHead - gags, the only head devices in this pool. AllowHands - gloves. Arm cuffs do not bind and always stay in
		String[] FreeSlots = new String[20]
''')
sub('''			If !akActor.WornHasKeyword(zad_DeviousGag)
				FreeSlots[Index] = "Gags"
''', '''			If AllowHead && !akActor.WornHasKeyword(zad_DeviousGag)
				FreeSlots[Index] = "Gags"
''')
sub('''			If !akActor.WornHasKeyword(zad_DeviousGloves)
				FreeSlots[Index] = "Gloves"
''', '''			If AllowHands && !akActor.WornHasKeyword(zad_DeviousGloves)
				FreeSlots[Index] = "Gloves"
''')
# empty state: DD not installed
sub('''Function EquipRandomDds(Actor akActor, Int Quantity)
EndFunction
''', '''Function EquipRandomDds(Actor akActor, Int Quantity)
EndFunction

Function EquipRandomDdsEx(Actor akActor, Int Quantity, Bool AllowHead, Bool AllowHands)
EndFunction

Bool Function IsPlayerInKennel()
	Location Here = PlayerRef.GetCurrentLocation()
	Return Here && Here == Menu._SLS_KennelWhiterunLocation ; one cell serves the kennels of every hold
EndFunction
''')
open(os.path.join(ROOT, 'src', NAME), 'w', encoding='ascii', newline='').write(s.replace('\n', '\r\n'))
print('ok', NAME)
