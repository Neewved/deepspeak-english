"""Checks each sample: does Whisper hear the right words, and how lively is the pitch."""
import glob, json, os, re, sys
import numpy as np, librosa
from faster_whisper import WhisperModel

d = sys.argv[1]
texts = json.load(open('tool/voice/lab_texts.json'))
logs = {}
for f in glob.glob(f'{d}/*-log.json'):
    logs.update(json.load(open(f)))
asr = WhisperModel('small.en', device='cpu', compute_type='int8')

def words(s):
    return re.findall(r"[a-z']+", s.lower().replace("’", "'"))

def wer(ref, hyp):
    r, h = words(ref), words(hyp)
    dp = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        prev, dp[0] = dp[0], i
        for j in range(1, len(h) + 1):
            cur = dp[j]
            dp[j] = min(dp[j] + 1, dp[j - 1] + 1, prev + (r[i - 1] != h[j - 1]))
            prev = cur
    return dp[len(h)] / max(1, len(r))

rows = []
for f in sorted(glob.glob(f'{d}/*.wav')):
    name = os.path.basename(f)[:-4]
    key = name.rsplit('-', 1)[1]
    segs, _ = asr.transcribe(f, beam_size=5, language='en')
    heard = ' '.join(s.text for s in segs)
    y, sr = librosa.load(f, sr=16000)
    f0, voiced, _ = librosa.pyin(y, fmin=60, fmax=400, sr=sr)
    f0 = f0[voiced & ~np.isnan(f0)]
    semis = 12 * np.log2(f0 / np.median(f0)) if len(f0) else np.array([0])
    rows.append({
        'name': name, 'wer': round(wer(texts[key], heard), 3),
        'pitch_range_semitones': round(float(np.percentile(semis, 95) - np.percentile(semis, 5)), 1),
        'pitch_sd_semitones': round(float(np.std(semis)), 2),
        'rms_sd_db': round(float(np.std(20 * np.log10(librosa.feature.rms(y=y)[0] + 1e-5))), 2),
        **logs.get(name, {}), 'heard': heard.strip(),
    })
    print(rows[-1], flush=True)
json.dump(rows, open(f'{d}/report.json', 'w'), indent=1, ensure_ascii=False)
with open(f'{d}/README.md', 'w') as o:
    o.write('| sample | WER | pitch range (st) | pitch sd | loudness sd | gen s | audio s |\n|---|---|---|---|---|---|---|\n')
    for r in rows:
        o.write(f"| [{r['name']}]({r['name']}.mp3) | {r['wer']} | {r['pitch_range_semitones']} | {r['pitch_sd_semitones']} | {r['rms_sd_db']} | {r.get('seconds')} | {r.get('audio')} |\n")
