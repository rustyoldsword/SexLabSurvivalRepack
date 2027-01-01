# SLS_Main.UpdateBeggingDialogFactors wiped a self-degradation deal on every new talk with its giver: it cleared the Dnpc
# alias and then compared that empty alias with the speaker. The giver of a running deal is alias 1 (QuestGiver) of
# _SLS_BeggingSelfDegradation (01FC2D), the alias SLS's own reward line checks. Safe to run again.
P = 'C:/Modding/MO2/work/SLSFramework/papyrus/source/SLS_Main.psc'
raw = open(P, 'rb').read()
nl = b'\r\n' if b'\r\n' in raw else b'\n'
s = raw.decode('utf-8').replace('\r\n', '\n')
OLD = '\t\tIf Dnpc.GetReference() != akSpeaker ; If player accepted a new degradation deal, clear what the old npc wanted\n'
NEW = ('\t\t; fixed 2026-12-30: Dnpc was cleared just above, so this was always true and a running deal was lost\n'
       '\t\tQuest Deal = Game.GetFormFromFile(0x01FC2D, "SL Survival.esp") as Quest\n'
       '\t\tIf !Deal.IsRunning() || (Deal.GetAlias(1) as ReferenceAlias).GetReference() != akSpeaker'
       ' ; If player accepted a new degradation deal, clear what the old npc wanted\n')
if NEW in s:
    print('already patched')
else:
    assert s.count(OLD) == 1
    open(P, 'wb').write(s.replace(OLD, NEW).replace('\n', nl.decode()).encode('utf-8'))
    print('patched')
