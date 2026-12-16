"""Joins the recorded takes into a few audio files and writes the index.

    python tool/voice/assemble.py IN_DIR [NARRATOR]

With NARRATOR (ryan, dan, brit), the lines and paragraphs go to
assets/voice/NARRATOR/ with their own index.json; the app lays that index
over the shared one (single words) when the learner picks that narrator.

Reads IN_DIR/*.json from generate.py and writes assets/voice/KIND.m4a for
every kind that has takes (lines, words, paras), plus assets/voice/index.json.
Kinds with no takes in IN_DIR keep what the index already has, so the
paragraphs can be recorded on their own. A whole paragraph wins over a line
with the same words. Each clip sits between short silences so that a clip
never starts or ends inside a word.
"""
import glob
import json
import os
import subprocess
import sys

import numpy as np
import soundfile as sf

SR = 24000
GAP = np.zeros(int(0.25 * SR), np.float32)
d = sys.argv[1]
NARRATOR = sys.argv[2] if len(sys.argv) > 2 else ''
DIR = f'assets/voice/{NARRATOR}/' if NARRATOR else 'assets/voice/'
os.makedirs(DIR, exist_ok=True)
INDEX = DIR + 'index.json'
PARAS = DIR + 'paras.m4a'

old = json.load(open(INDEX)) if os.path.exists(INDEX) else {'files': [], 'items': {}}
files = list(old['files'])
items = dict(old['items'])
report = []
wrote = 0
for kind in ['lines', 'words', 'paras']:
    takes = {}
    for f in sorted(glob.glob(f'{d}/{kind}-*.json')):
        takes.update(json.load(open(f)))
    if not takes:
        continue
    path = f'{DIR}{kind}.m4a'
    if path not in files:
        files.append(path)
    idx = files.index(path)
    items = {k: v for k, v in items.items() if v[0] != idx}
    paras = files.index(PARAS) if PARAS in files else -1
    chunks = [GAP]
    pos = len(GAP)
    for text in sorted(takes):
        v = takes[text]
        if v['err'] > 0.15:
            # The phone voice reads this one: better plain than wrong.
            report.append((v['err'], text))
            continue
        if kind != 'paras' and items.get(v['key'], [None])[0] == paras:
            continue
        a, sr = sf.read(f"{d}/wav/{v['wav']}", dtype='float32')
        assert sr == SR
        start = int(pos / SR * 1000)
        chunks += [a, GAP]
        pos += len(a) + len(GAP)
        end = start + int(len(a) / SR * 1000)
        items[v['key']] = [idx, start, end, v['words']]
        wrote += 1
    audio = np.concatenate(chunks)
    sf.write('/tmp/joined.wav', audio, SR)
    # AAC in MP4 seeks to the exact sample, which the clips need.
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', '/tmp/joined.wav',
                    '-ac', '1', '-ar', str(SR), '-c:a', 'aac', '-b:a', '40k',
                    '-movflags', '+faststart', path], check=True)
    print(kind, len(takes), 'clips,', round(len(audio) / SR / 60, 1), 'min')
if not wrote:
    sys.exit('no takes found, nothing written')
json.dump({'files': files, 'items': items},
          open(INDEX, 'w'), ensure_ascii=False, separators=(',', ':'))
report.sort(reverse=True)
print(len(report), 'takes left out, Whisper heard other words:')
for err, text in report[:40]:
    print(f'  {err:.2f} {text}')
