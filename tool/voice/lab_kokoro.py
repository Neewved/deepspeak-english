"""Speaks the lab texts with several Kokoro voices; writes wav files and timings."""
import json, sys, time
import numpy as np, soundfile as sf
from kokoro import KPipeline

out = sys.argv[1]
texts = json.load(open('tool/voice/lab_texts.json'))
pipes = {'a': KPipeline(lang_code='a'), 'b': KPipeline(lang_code='b')}
log = {}
for v in ['am_michael', 'am_fenrir', 'am_puck', 'am_echo', 'af_heart', 'af_bella', 'bm_george', 'bm_fable']:
    for k, t in texts.items():
        t0 = time.time()
        audio = np.concatenate([r.audio.numpy() for r in pipes[v[0]](t, voice=v, speed=1.0)])
        name = f'kokoro-{v}-{k}'
        sf.write(f'{out}/{name}.wav', audio, 24000)
        log[name] = {'seconds': round(time.time() - t0, 2), 'audio': round(len(audio) / 24000, 2)}
        print(name, log[name], flush=True)
json.dump(log, open(f'{out}/kokoro-log.json', 'w'), indent=1)
