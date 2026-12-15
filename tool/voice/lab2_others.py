"""The same lab texts with Kokoro and Chatterbox, each read in one go.

    python tool/voice/lab2_others.py ENGINE OUT_DIR
"""
import json
import sys

import numpy as np
import soundfile as sf

ENGINE, OUT = sys.argv[1], sys.argv[2]
texts = json.load(open('tool/voice/lab2_texts.json'))
if ENGINE == 'kokoro':
    from kokoro import KPipeline
    pipe = KPipeline(lang_code='a')
    for v in ['am_michael', 'am_fenrir', 'af_heart']:
        for k, t in texts.items():
            a = np.concatenate([r.audio.numpy() for r in pipe(t, voice=v, speed=0.92)])
            sf.write(f'{OUT}/kokoro-{v}-{k}.wav', a, 24000)
            print(v, k, flush=True)
else:
    import torch
    from chatterbox.tts import ChatterboxTTS
    model = ChatterboxTTS.from_pretrained(device='cpu')
    for ex, cfg in [(0.95, 0.3), (0.6, 0.5)]:
        for k, t in texts.items():
            torch.manual_seed(1000)
            wav = model.generate(t, exaggeration=ex, cfg_weight=cfg)
            sf.write(f'{OUT}/chatterbox-ex{ex}-{k}.wav', wav.squeeze(0).numpy(), model.sr)
            print(ex, k, flush=True)
