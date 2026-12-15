"""Speaks the lab texts with Qwen3-TTS (Apache 2.0) on the CPU.

    python tool/voice/lab2_qwen.py MODE OUT_DIR

MODE custom: the built-in English speakers with a storyteller instruction.
MODE design: a voice described in words.
"""
import json
import sys
import time

import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

MODE, OUT = sys.argv[1], sys.argv[2]
texts = json.load(open('tool/voice/lab2_texts.json'))
torch.set_num_threads(4)
STYLE = ('Tell this like a warm, lively storyteller teaching English to learners: '
         'natural and expressive, smiling, with real emotion in the dialogue, '
         'clear words, a relaxed medium pace and short natural pauses between sentences.')
log = {}
if MODE == 'custom':
    model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice',
                                          device_map='cpu', dtype=torch.float32)
    runs = [(f'qwen-{spk.lower()}', dict(speaker=spk, instruct=STYLE)) for spk in ['Aiden', 'Ryan']]
    say = model.generate_custom_voice
else:
    model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign',
                                          device_map='cpu', dtype=torch.float32)
    runs = [('qwen-design', dict(instruct=(
        'A warm, friendly American man in his thirties, an energetic English teacher '
        'telling a short story to his students. Expressive and natural, with a smile in '
        'his voice, clear words, a relaxed medium pace and natural pauses.')))]
    say = model.generate_voice_design
for name, kw in runs:
    for k, t in texts.items():
        t0 = time.time()
        wavs, sr = say(text=t, language='English', **kw)
        sf.write(f'{OUT}/{name}-{k}.wav', wavs[0], sr)
        log[f'{name}-{k}'] = {'seconds': round(time.time() - t0, 1), 'audio': round(len(wavs[0]) / sr, 1)}
        print(name, k, log[f'{name}-{k}'], flush=True)
json.dump(log, open(f'{OUT}/{MODE}-log.json', 'w'), indent=1)
