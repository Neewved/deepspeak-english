"""Joins the recorded takes into a few audio files and writes the index.

    python tool/voice/assemble.py IN_DIR

Reads IN_DIR/*.json from generate.py, writes assets/voice/lines.m4a,
assets/voice/words.m4a and assets/voice/index.json. Each clip sits between
short silences so that a clip never starts or ends inside a word.
"""
import glob
import json
import subprocess
import sys

import numpy as np
import soundfile as sf

SR = 24000
GAP = np.zeros(int(0.25 * SR), np.float32)
d = sys.argv[1]
files = []
items = {}
report = []
for kind in ['lines', 'words']:
    takes = {}
    for f in sorted(glob.glob(f'{d}/{kind}-*.json')):
        takes.update(json.load(open(f)))
    if not takes:
        continue
    idx = len(files)
    path = f'assets/voice/{kind}.m4a'
    files.append(path)
    chunks = [GAP]
    pos = len(GAP)
    for text in sorted(takes):
        v = takes[text]
        if v['err'] > 0.15:
            # The phone voice reads this one: better plain than wrong.
            report.append((v['err'], text))
            continue
        a, sr = sf.read(f"{d}/wav/{v['wav']}", dtype='float32')
        assert sr == SR
        start = int(pos / SR * 1000)
        chunks += [a, GAP]
        pos += len(a) + len(GAP)
        end = start + int(len(a) / SR * 1000)
        items[v['key']] = [idx, start, end, v['words']]
    audio = np.concatenate(chunks)
    sf.write('/tmp/joined.wav', audio, SR)
    # AAC in MP4 seeks to the exact sample, which the clips need.
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', '/tmp/joined.wav',
                    '-ac', '1', '-ar', str(SR), '-c:a', 'aac', '-b:a', '40k',
                    '-movflags', '+faststart', path], check=True)
    print(kind, len(takes), 'clips,', round(len(audio) / SR / 60, 1), 'min')
if not items:
    sys.exit('no takes found, nothing written')
json.dump({'files': files, 'items': items},
          open('assets/voice/index.json', 'w'), ensure_ascii=False, separators=(',', ':'))
report.sort(reverse=True)
print(len(report), 'takes left out, Whisper heard other words:')
for err, text in report[:40]:
    print(f'  {err:.2f} {text}')
