"""Where the attacker's hands are over the slap clip, in his own frame (x = to his right, y = ahead of him, z = up).

Used to choose the spot of the frontal slap (SLSFramework\\src\\SlapRoute.h, kFrontSpot).
usage: python slap_reach.py <clip.xml from hkxc> [chest height, default 95]
"""
import os
import re
import sys

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(W, 'DiaryOfMineNG', 'tools'))
from hkx_pose import Clip, get, skeleton, world  # noqa: E402

skel = skeleton(os.path.join(W, 'DiaryOfMineNG', 'tools', 'data', 'skeleton_anim.xml'))
clip = Clip(open(sys.argv[1], encoding='utf-8').read(), skel[0])
frames = int(re.search(r'numFrames">(\d+)', clip.xml).group(1))
length = float(re.search(r'name="duration">([^<]*)', clip.xml).group(1))
print('frames', frames, 'length', length)
for k in range(int(1.2 / 0.05) + 1):
    t = k * 0.05
    w = world(clip, skel, min(frames - 1, t / length * (frames - 1)))
    row = ['%.2f' % t]
    for b in ('NPC Pelvis', 'NPC L Hand', 'NPC R Hand', 'NPC L Finger20', 'NPC R Finger20'):
        row.append('%s %s' % (b[4:12], ' '.join('%6.1f' % v for v in get(w, b))))
    print(' | '.join(row))
