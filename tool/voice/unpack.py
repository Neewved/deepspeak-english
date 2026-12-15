"""Takes clips back out of the bundled audio, as generate.py would write them.

    python tool/voice/unpack.py KIND OUT_DIR

Writes OUT_DIR/KIND-old.json and OUT_DIR/wav/*.wav for every clip of
assets/voice/KIND.m4a, so that tool/voice/pace.py can work on them.
"""
import json
import os
import subprocess
import sys

import soundfile as sf

KIND, OUT = sys.argv[1], sys.argv[2]
SR = 24000
idx = json.load(open('assets/voice/index.json'))
file = idx['files'].index(f'assets/voice/{KIND}.m4a')
texts = {k: t for t, k in json.load(open('tool/voice/texts.json'))[KIND]}
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', f'assets/voice/{KIND}.m4a',
                '-ac', '1', '-ar', str(SR), '/tmp/unpack.wav'], check=True)
a, sr = sf.read('/tmp/unpack.wav', dtype='float32')
os.makedirs(f'{OUT}/wav', exist_ok=True)
out = {}
for n, (key, (f, start, end, words)) in enumerate(sorted(idx['items'].items())):
    if f != file or key not in texts:
        continue
    name = f'{KIND}-old-{n}.wav'
    sf.write(f'{OUT}/wav/{name}', a[start * SR // 1000:end * SR // 1000], SR)
    out[texts[key]] = {'key': key, 'wav': name, 'words': words, 'err': 0.0}
json.dump(out, open(f'{OUT}/{KIND}-old.json', 'w'), ensure_ascii=False)
print(KIND, len(out), 'clips unpacked')
