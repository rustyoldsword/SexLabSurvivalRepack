# Shame tasks (plan ..\shame_tasks\TZ-RU.md, texts ..\shame_tasks\shame_tasks.csv) for SL Survival - Revision Tweaks.esp.
#   python -I gen_shame.py create           -> manifest_sh_create.json (housecarl_create in_place)
#   python -I gen_shame.py apply <ids.json> -> manifest_sh_apply.json (starting topics into their branches)
#   python -I gen_shame.py export <ids.json> <out dir> -> lines.csv + paths.csv for VoiceForge
# ids.json: {editorid: formid} of the created records. The scripts hold the ids of the globals (876-881), the quest
# (882) and the five Say topics (883-887): apply checks them.
import csv
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEXTS = os.path.join(HERE, '..', 'shame_tasks', 'shame_tasks.csv')
SLS = 'SL Survival.esp'
P = 'SL Survival - Revision Tweaks.esp'
TIF = '_SLSRT_TIF_Shame'
Q = '@_SLSRT_Shame'
BEGGING, BEG_BRANCH, NPC_WANTS, LAST_WANT = (f'{x}:{SLS}' for x in ('01C004', '01C006', '01C578', '03693F'))
GLOBALS = [('EnableMarket', '1'), ('EnableSpank', '1'), ('Chance', '50'), ('Gap', '48'), ('Watchers', '3'), ('Hours', '24'),
           ('Offer', '0'), ('Task', '0'), ('Stage', '0'), ('Want', '0'), ('GuardOk', '0'), ('Quiet', '1')]
FIXED = {**{f'_SLSRT_SH_{n}': 0x876 + i for i, (n, _) in enumerate(GLOBALS)}, '_SLSRT_Shame': 0x882,
         '_SLSRT_SH_SeeMK': 0x883, '_SLSRT_SH_SeeSP': 0x884, '_SLSRT_SH_Hit': 0x885,
         '_SLSRT_SH_LaterMK': 0x886, '_SLSRT_SH_LaterSP': 0x887}
MALE = {'MK_SEE_02', 'MK_SEE_03', 'MK_SEE_06', 'MK_SEE_08', 'SP_SEE_02'}
FEMALE = {'MK_SEE_05', 'MK_SEE_07', 'SP_SEE_03'}
STARTS = ['DoneMK', 'DoneSP', 'BegSP', 'ThxSP']

T = {r['id']: r['text'] for r in csv.DictReader(open(TEXTS, encoding='utf-8-sig', newline=''))}
recs, lines = [], []


def cond(kind, fields, value, op='EqualTo'):
    return {'type': 'ConditionFloat', 'fields': {'CompareOperator': op, 'ComparisonValue': str(value)},
            'sets': [{'path': 'Data', 'compose': {'type': kind + 'ConditionData', 'fields': dict(fields, RunOnType='Subject')}}]}


def glob(name, value, op='EqualTo'):
    return cond('GetGlobalValue', {'Global': f'@_SLSRT_SH_{name}'}, value, op)


def alias(n):
    return cond('GetIsAliasRef', {'ReferenceAliasIndex': str(n)}, 1)


ADULT = cond('IsChild', {}, 0)


def topic(name, prompt, quest, branch=None):
    ops = [{'field_path': 'Quest', 'value': quest}, {'field_path': 'Subtype', 'value': 'Custom'},
           {'field_path': 'Category', 'value': 'Topic'}, {'field_path': 'Priority', 'value': '50'}]
    if branch:
        ops.append({'field_path': 'Branch', 'value': branch})
    if prompt:
        ops.append({'field_path': 'Name', 'value': T[prompt]})
    recs.append({'record_type': 'DialogTopic', 'editorid': f'_SLSRT_SH_{name}', 'ops': ops})


def fragment(choice):
    return {'field_path': 'VirtualMachineAdapter', 'compose': {'type': 'DialogResponsesAdapter', 'fields': {
        'Version': '5', 'ObjectFormat': '2'}, 'sets': [
        {'path': 'Scripts', 'verb': 'Add', 'compose': {'type': 'ScriptEntry', 'fields': {'Name': TIF, 'Flags': 'Local'},
         'sets': [{'path': 'Properties', 'verb': 'Add', 'compose': {'type': 'ScriptIntProperty', 'fields': {
             'Name': 'Choice', 'Flags': 'Edited', 'Data': str(choice)}}}]}},
        {'path': 'ScriptFragments.FileName', 'value': TIF},
        {'path': 'ScriptFragments.ExtraBindDataVersion', 'value': '2'},
        {'path': 'ScriptFragments.OnEnd', 'compose': {'type': 'ScriptFragment', 'fields': {
            'ScriptName': TIF, 'FragmentName': 'Fragment_0', 'ExtraBindDataVersion': '1'}}}]}}


def infos(parent, texts, conds=(), links=(), flags='', choice=None, prev='0', extra=None, quest='_SLSRT_Shame',
          topic_id=None, name=None):
    """one INFO per entry of texts; an entry is a tuple of csv ids said one after the other"""
    for n, ids in enumerate(texts, 1):
        eid = f'{name or parent}_{n:02d}'
        ops = [{'field_path': 'Responses', 'op': 'Add', 'compose': {'type': 'DialogResponse', 'fields': {
            'Text': T[i], 'Emotion': 'Neutral', 'EmotionValue': '50', 'ResponseNumber': str(k)}}} for k, i in enumerate(ids, 1)]
        bits = [b for b in (flags, 'Random' if len(texts) > 1 else '') if b]
        if bits:
            ops.append({'field_path': 'Flags.Flags', 'value': ', '.join(bits)})
        ops.append({'field_path': 'PreviousDialog', 'value': prev})
        own = list(conds) + [ADULT] + (extra or {}).get(ids, [])
        for i in ids:
            if i in MALE | FEMALE:
                own.append(cond('GetIsSex', {'MaleFemaleGender': 'Male' if i in MALE else 'Female'}, 1))
        ops += [{'field_path': 'Conditions', 'op': 'Add', 'compose': c} for c in own]
        ops += [{'field_path': 'LinkTo', 'op': 'Add', 'value': f'@_SLSRT_SH_{x}'} for x in links]
        if choice:
            ops.append(fragment(choice))
        recs.append({'record_type': 'DialogResponses', 'editorid': f'_SLSRT_SH_{eid}',
                     'parent': topic_id or f'_SLSRT_SH_{parent}', 'ops': ops})
        lines.extend((f'_SLSRT_SH_{eid}', k, i, quest, '_SLS_BeggingNpcWants' if topic_id else f'_SLSRT_SH_{parent}')
                     for k, i in enumerate(ids, 1))
        prev = f'@_SLSRT_SH_{eid}'
    return prev


def pick(prefix):
    return [(k,) for k in T if k.startswith(prefix)]


def build():
    for n, v in GLOBALS:
        recs.append({'record_type': 'GlobalFloat', 'editorid': f'_SLSRT_SH_{n}', 'ops': [{'field_path': 'Data', 'value': v}]})

    def objective(index, text, target):
        return {'field_path': 'Objectives', 'op': 'Add', 'compose': {'type': 'QuestObjective', 'fields': {
            'Index': str(index), 'DisplayText': text}, 'sets': [] if target is None else [
            {'path': 'Targets', 'verb': 'Add', 'compose': {'type': 'QuestObjectiveTarget', 'fields': {'AliasID': str(target)}}}]}}
    recs.append({'record_type': 'Quest', 'editorid': '_SLSRT_Shame', 'ops': [
        {'field_path': 'Name', 'value': 'The Price of Begging'}, {'field_path': 'Priority', 'value': '60'},
        {'field_path': 'Type', 'value': 'Misc'}, {'field_path': 'Flags', 'value': 'StartGameEnabled'}] + [
        {'field_path': 'Aliases', 'op': 'Add', 'compose': {'type': 'QuestAlias', 'fields': {
            'ID': str(i), 'Name': n, 'Type': 'Reference', 'Flags': 'Optional, AllowReuseInQuest'}}}
        for i, n in enumerate(('Giver', 'Market', 'Guard'))] + [
        {'field_path': 'NextAliasID', 'value': '3'},
        objective(10, 'Walk slowly through the whole market, naked and uncovered, in daylight', 1),
        objective(20, 'Beg a guard here to spank you', None),
        objective(25, 'Thank the guard', 2),
        objective(30, 'Go back for what you were promised', 0),
        {'field_path': 'VirtualMachineAdapter', 'compose': {'type': 'QuestAdapter', 'fields': {
            'Version': '5', 'ObjectFormat': '2'}, 'sets': [{'path': 'Scripts', 'verb': 'Add', 'compose': {
                'type': 'ScriptEntry', 'fields': {'Name': '_SLSRT_Shame', 'Flags': 'Local'}}}]}}]})

    # said out of a conversation, from the quest script
    for n in ('SeeMK', 'SeeSP', 'Hit', 'LaterMK', 'LaterSP'):
        topic(n, None, Q)
    infos('SeeMK', pick('MK_SEE'))
    infos('SeeSP', pick('SP_SEE'))
    infos('Hit', pick('SP_HIT'))
    infos('LaterMK', pick('MK_LATER'))
    infos('LaterSP', pick('SP_LATER'))

    # the offer, in SLS's own begging conversation
    prev = LAST_WANT
    for number, t in ((1, 'MK'), (2, 'SP')):
        for name, prompt in (('Yes1', 'YES_01'), ('Yes2', 'YES_02'), ('Soft', 'SOFT_01'), ('No', 'NO_01')):
            topic(name + t, f'{t}_{prompt}', BEGGING, BEG_BRANCH)
        for name in ('Yes1', 'Yes2'):
            infos(name + t, pick(t + '_ACC'), flags='Goodbye', choice=number, quest='_SLS_Begging')
        infos('Soft' + t, pick(t + '_PLD'), links=[f'Yes1{t}', f'No{t}'], quest='_SLS_Begging')
        infos('No' + t, pick(t + '_REF'), flags='Goodbye', quest='_SLS_Begging')
        offers = [(f'{t}_OFFER_{n:02d}', f'{t}_RULE_{(n - 1) % 2 + 1:02d}') for n in range(1, 5)]
        prev = infos('Offer' + t, offers, [glob('Offer', number)], [f'{x}{t}' for x in ('Yes1', 'Yes2', 'Soft', 'No')],
                     prev=prev, quest='_SLS_Begging', topic_id=NPC_WANTS)

    # going back to the one who asked for it
    for number, t in ((1, 'MK'), (2, 'SP')):
        start = f'Done{t}'
        topic(start, f'{t}_DONE_01', Q)
        recs.append({'record_type': 'DialogBranch', 'editorid': f'_SLSRT_SH_{start}Branch', 'ops': [
            {'field_path': 'Quest', 'value': Q}, {'field_path': 'Flags', 'value': 'TopLevel'},
            {'field_path': 'StartingTopic', 'value': f'@_SLSRT_SH_{start}'}]})
        for n in (1, 2, 3):
            topic(f'Ans{n}{t}', f'{t}_ANS_{n:02d}', Q, f'@_SLSRT_SH_{start}Branch')
            replies = [(f'{t}_RSP_{n:02d}', f'{t}_PAY_{k:02d}') for k in (1, 2)]
            infos(f'Ans{n}{t}', replies, [alias(0)], flags='Goodbye', choice=11,
                  extra={r: [glob('Want', 0)] for r in replies if r[1] == 'SP_PAY_01'})
        giver = [alias(0), glob('Task', number), glob('Quiet', 1)]
        last = infos(start, pick(t + '_ASK'), giver + [glob('Stage', 2)], [f'Ans{n}{t}' for n in (1, 2, 3)])
        infos(start, pick(t + '_LIE'), giver + [glob('Stage', 1)], flags='Goodbye', prev=last, name=f'Lie{t}')

    # the guard
    guard = [cond('IsGuard', {}, 1), cond('GetPlayerTeammate', {}, 0)]
    topic('BegSP', 'SP_BEG_01', Q)
    recs.append({'record_type': 'DialogBranch', 'editorid': '_SLSRT_SH_BegSPBranch', 'ops': [
        {'field_path': 'Quest', 'value': Q}, {'field_path': 'Flags', 'value': 'TopLevel'},
        {'field_path': 'StartingTopic', 'value': '@_SLSRT_SH_BegSP'}]})
    for n, count in ((1, 6), (2, 4), (3, 8)):
        topic(f'Beg{n}SP', f'SP_BEG2_{n:02d}', Q, '@_SLSRT_SH_BegSPBranch')
        infos(f'Beg{n}SP', [(f'SP_GO_{n:02d}',)], guard, flags='Goodbye', choice=count)
    infos('BegSP', pick('SP_LOUD'), guard + [glob('GuardOk', 1)], ['Beg1SP', 'Beg2SP', 'Beg3SP'])
    topic('ThxSP', 'SP_THX_01', Q)
    recs.append({'record_type': 'DialogBranch', 'editorid': '_SLSRT_SH_ThxSPBranch', 'ops': [
        {'field_path': 'Quest', 'value': Q}, {'field_path': 'Flags', 'value': 'TopLevel'},
        {'field_path': 'StartingTopic', 'value': '@_SLSRT_SH_ThxSP'}]})
    infos('ThxSP', pick('SP_END'), [alias(2), glob('Stage', 3), glob('Quiet', 1)], flags='Goodbye', choice=10)

    used = {i for _, _, i, _, _ in lines} | {T_id for T_id in T if T_id.split('_')[1] in
                                             ('YES', 'SOFT', 'NO', 'DONE', 'ANS', 'BEG', 'BEG2', 'THX')}
    assert used == set(T), set(T) ^ used


def save(name, data):
    json.dump(data, open(os.path.join(HERE, name), 'w', encoding='utf-8'), indent=1)
    print(name, len(data))


def apply(ids):
    wrong = {e: ids.get(e) for e, n in FIXED.items() if int(ids[e][:6], 16) != n}
    assert not wrong, wrong
    save('manifest_sh_apply.json', [{'formid': ids[f'_SLSRT_SH_{s}'], 'field_path': 'Branch',
                                     'value': ids[f'_SLSRT_SH_{s}Branch']} for s in STARTS])


def prefix(quest, topic_name):
    q, t = quest.lower(), topic_name.lower()
    if len(q) + len(t) > 25:
        q, t = q[:10], t[:15]
    return f'{q}_{t}'


def export(ids, out):
    os.makedirs(out, exist_ok=True)
    voices = sorted(os.listdir(os.path.join('C:/Modding/MO2/mods/SexLab Survival Repack/Sound/Voice', P)))
    assert not [v for v in voices if 'child' in v]
    male = [v for v in voices if not v.startswith(('female', 'dlc1female', 'dlc2female', 'dlc1ld', 'dlc1serana'))]
    female = [v for v in voices if v not in male]
    guards = ['maleguard', 'malenord', 'malesoldier', 'malecommander', 'malenordcommander', 'maleeventoned', 'malebrute',
              'maleorc', 'maledarkelf', 'malekhajiit', 'maleargonian', 'malecommoner', 'femalecommander', 'femalenord']
    when = {r['id']: (r['speaker'], r['when_played']) for r in csv.DictReader(open(TEXTS, encoding='utf-8-sig', newline=''))}
    rows, paths, seen = [], [], {}
    for eid, k, i, quest, topic_name in lines:
        who, note = when[i]
        info = ids[eid]
        rows.append([i if i not in seen else f'{i}_{seen[i]}', info, k, 'yes', T[i], T[i], who, note])
        seen[i] = seen.get(i, 1) + 1
        vts = guards if who == 'Guard' else male if i in MALE else female if i in FEMALE else voices
        fuz = f'{prefix(quest, topic_name)}_{int(info[:6], 16):08x}_{k}.fuz'
        paths += [[f'Sound/Voice/{P}/{v}/{fuz}', info, k, v] for v in vts]
    # the two files VoiceForge imports (its templates\\README-RU.md): drop the folder on its window
    for name, head, data in (
            ('lines.csv', ['id', 'info_formid', 'response_number', 'needs_voice', 'voice_text (stage directions removed)',
                           'subtitle_text (as in game unchanged)', 'speaker', 'when'], rows),
            ('paths.csv', ['game_path (relative to Data)', 'info_formid', 'response_number', 'voice_type'], paths)):
        with open(os.path.join(out, name), 'w', encoding='utf-8-sig', newline='') as f:
            w = csv.writer(f)
            w.writerow(head)
            w.writerows(data)
    print(len(rows), 'lines,', len(paths), 'files,', len({(T[i], p[3]) for (_, _, i, _, _), r in zip(lines, rows)
                                                          for p in paths if p[1] == r[1] and p[2] == r[2]}), 'to generate')


if __name__ == '__main__':
    build()
    if sys.argv[1] == 'create':
        save('manifest_sh_create.json', recs)
    else:
        created = json.load(open(sys.argv[2], encoding='utf-8'))
        apply(created) if sys.argv[1] == 'apply' else export(created, sys.argv[3])
