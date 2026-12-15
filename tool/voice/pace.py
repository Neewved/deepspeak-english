"""Gives the recorded takes a storyteller's pace.

    python tool/voice/pace.py IN_DIR OUT_DIR [TEMPO]

Chatterbox reads fast (about 250 words a minute) and runs sentences
together. For every take in IN_DIR (from generate.py or unpack.py) this adds
a breath after each sentence and a short one after each comma, then slows the
whole take down without changing the pitch (Rubber Band, TEMPO 0.78 by
default), and moves the word times to match. Whisper listens to the result
again when faster-whisper is installed. Writes the same layout to OUT_DIR.
"""
import difflib
import glob
import json
import os
import re
import subprocess
import sys

import numpy as np
import soundfile as sf

sys.path.insert(0, os.path.dirname(__file__))
from norm import normalize_words  # noqa: E402

SR = 24000
IN, OUT = sys.argv[1], sys.argv[2]
TEMPO = float(sys.argv[3]) if len(sys.argv) > 3 else 0.78
STOP_MS, COMMA_MS = (300, 120) if os.environ.get('PAUSES', '1') == '1' else (0, 0)
os.makedirs(f'{OUT}/wav', exist_ok=True)


def breaks(text):
    """For each word (as the key counts them), the pause to add after it."""
    out = []
    for m in re.finditer(r'[^\s\-–—/]+', text):
        tok = m.group(0)
        n = len(normalize_words(tok))
        if n == 0:
            continue
        end = tok.rstrip('"”’\')')
        pause = STOP_MS if end[-1:] in '.!?' else COMMA_MS if end[-1:] in ',;:' else 0
        out += [0] * (n - 1) + [pause]
    if out:
        out[-1] = 0
    return out


def quietest(a, lo, hi):
    """The quietest 20 ms in [lo, hi) samples, as a cut point."""
    lo, hi = max(0, lo), min(len(a), hi)
    if hi - lo < 480:
        return hi
    win = 480
    best, at = None, hi
    for s in range(lo, hi - win, 120):
        e = float(np.sum(a[s:s + win] ** 2))
        if best is None or e < best:
            best, at = e, s + win // 2
    return at


def to16k(a):
    """The take as 16 kHz samples for Whisper, so it needs no audio decoder
    (qwen-tts pins a PyAV that faster-whisper's decoder can't open)."""
    from scipy.signal import resample_poly
    return resample_poly(np.asarray(a, dtype=np.float32), 2, 3).astype(np.float32)


def stretch(a):
    sf.write('/tmp/pace-in.wav', a, SR)
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', '/tmp/pace-in.wav',
                    '-af', f'rubberband=tempo={TEMPO}:transients=smooth:detector=soft:'
                    'window=standard:pitchq=quality:formant=preserved',
                    '-ar', str(SR), '-ac', '1', '/tmp/pace-out.wav'], check=True)
    b, _ = sf.read('/tmp/pace-out.wav', dtype='float32')
    return b


try:
    from faster_whisper import WhisperModel
    asr = WhisperModel('small.en', device='cpu', compute_type='int8',
                       cpu_threads=os.cpu_count())
except Exception:  # noqa: BLE001
    asr = None


def heard_wrong(b, key, text):
    if asr is None:
        return 0.0
    segs, _ = asr.transcribe(to16k(b), language='en', beam_size=5,
                             initial_prompt=text)
    hw = [n for s in segs for n in normalize_words(s.text)]
    want = key.split(' ')
    ops = difflib.SequenceMatcher(a=want, b=hw, autojunk=False).get_opcodes()
    return sum(max(i2 - i1, j2 - j1) for op, i1, i2, j1, j2 in ops if op != 'equal') / max(1, len(want))


for f in sorted(glob.glob(f'{IN}/*.json')):
    takes = json.load(open(f))
    done = {}
    worse = 0
    for text, v in takes.items():
        a, sr = sf.read(f"{IN}/wav/{v['wav']}", dtype='float32')
        assert sr == SR
        words = v['words']
        pauses = breaks(text)
        if len(pauses) != len(words):
            pauses = [0] * len(words)
        parts, times, added, last = [], [], 0, 0
        for i, t in enumerate(words):
            times.append(t + added)
            if pauses[i] and i + 1 < len(words):
                nxt = words[i + 1] * SR // 1000
                cut = quietest(a, nxt - int(0.25 * SR), nxt - int(0.02 * SR))
                cut = max(cut, last)
                parts += [a[last:cut], np.zeros(pauses[i] * SR // 1000, np.float32)]
                added += pauses[i]
                last = cut
                # The next word may start before the cut: keep its time.
        parts.append(a[last:])
        b = stretch(np.concatenate(parts))
        times = [int(t / TEMPO) for t in times]
        err = heard_wrong(b, v['key'], text)
        if err > max(0.15, v['err'] + 0.05):
            # Pacing made it worse to the ear: keep the take as it was.
            worse += 1
            b, times, err = a, words, v['err']
        sf.write(f"{OUT}/wav/{v['wav']}", b, SR)
        done[text] = {**v, 'words': times, 'err': round(err, 3)}
    json.dump(done, open(f'{OUT}/{os.path.basename(f)}', 'w'), ensure_ascii=False)
    print(os.path.basename(f), len(done), 'takes paced,', worse, 'kept as they were', flush=True)
