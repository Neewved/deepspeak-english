"""Speaks the lab texts with Chatterbox at several expressiveness settings."""
import json, sys, time
import torchaudio as ta
from chatterbox.tts import ChatterboxTTS

out = sys.argv[1]
texts = json.load(open('tool/voice/lab_texts.json'))
model = ChatterboxTTS.from_pretrained(device='cpu')
log = {}
for ex, cfg in [(0.5, 0.5), (0.8, 0.3), (1.1, 0.3)]:
    for k, t in texts.items():
        t0 = time.time()
        wav = model.generate(t, exaggeration=ex, cfg_weight=cfg)
        name = f'chatterbox-ex{ex}-{k}'
        ta.save(f'{out}/{name}.wav', wav, model.sr)
        log[name] = {'seconds': round(time.time() - t0, 2), 'audio': round(wav.shape[-1] / model.sr, 2)}
        print(name, log[name], flush=True)
json.dump(log, open(f'{out}/chatterbox-log.json', 'w'), indent=1)
