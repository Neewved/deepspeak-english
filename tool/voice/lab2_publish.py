"""Paces the Chatterbox samples, measures every sample and writes the page.

    python tool/voice/lab2_publish.py IN_DIR OUT_DIR
"""
import glob
import json
import os
import subprocess
import sys

import soundfile as sf
from faster_whisper import WhisperModel

IN, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
texts = json.load(open('tool/voice/lab2_texts.json'))
for f in glob.glob(f'{IN}/chatterbox-ex0.95-*.wav'):
    paced = f.replace('chatterbox-ex0.95', 'chatterbox-paced')
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', f, '-af',
                    'rubberband=tempo=0.78:transients=smooth:detector=soft:pitchq=quality:formant=preserved',
                    paced], check=True)
asr = WhisperModel('small.en', device='cpu', compute_type='int8')
rows = []
for f in sorted(glob.glob(f'{IN}/*.wav')):
    name = os.path.basename(f)[:-4]
    key = name.rsplit('-', 1)[1]
    if key not in texts:
        texts[key] = open(f[:-4] + '.txt').read() if os.path.exists(f[:-4] + '.txt') else ''
    a, sr = sf.read(f)
    secs = len(a) / sr
    wpm = len(texts[key].split()) / secs * 60 if texts[key] else 0
    segs, _ = asr.transcribe(f, language='en')
    heard = ' '.join(s.text.strip() for s in segs)
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', f, '-ac', '1', '-b:a', '64k',
                    f'{OUT}/{name}.mp3'], check=True)
    rows.append((key, name, round(secs, 1), round(wpm), heard))
with open(f'{OUT}/README.md', 'w') as fh:
    fh.write('# Voice lab 2\n\n| text | sample | seconds | words/min | Whisper heard |\n|---|---|---|---|---|\n')
    for key, name, secs, wpm, heard in sorted(rows):
        fh.write(f'| {key} | [{name}]({name}.mp3) | {secs} | {wpm} | {heard} |\n')
print(open(f'{OUT}/README.md').read())
