"""British storyteller voices for the lab texts: Qwen3-TTS voices described
in words, and Kokoro's British voices.

    python tool/voice/lab3.py ENGINE OUT_DIR
"""
import json
import sys

import numpy as np
import soundfile as sf

ENGINE, OUT = sys.argv[1], sys.argv[2]
texts = json.load(open('tool/voice/lab2_texts.json'))
texts = {k: texts[k] for k in ['tree', 'ministory']}
if ENGINE == 'kokoro':
    from kokoro import KPipeline
    pipe = KPipeline(lang_code='b')
    for v in ['bm_george', 'bm_fable', 'bm_lewis', 'bm_daniel']:
        for k, t in texts.items():
            a = np.concatenate([r.audio.numpy() for r in pipe(t, voice=v, speed=0.92)])
            sf.write(f'{OUT}/kokoro-{v}-{k}.wav', a, 24000)
            print(v, k, flush=True)
else:
    import torch
    from qwen_tts import Qwen3TTSModel
    torch.set_num_threads(4)
    model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign',
                                          device_map='cpu', dtype=torch.float32)
    looks = {
        'qwen-british-warm': (
            'A middle-aged English man from southern England with a soft, warm, slightly husky '
            'voice and a gentle dry wit. He tells a short story to friends in a relaxed, '
            'conversational way: understated, natural and sincere, with small hesitations, '
            'clear words, a medium-slow pace and natural pauses.'),
        'qwen-british-bright': (
            'An English man in his forties with a friendly, expressive British accent, like a '
            'favourite teacher reading a story aloud: warm, a little playful, natural rhythm, '
            'real feeling in the dialogue, clear words and natural pauses between sentences.'),
    }
    for name, look in looks.items():
        for k, t in texts.items():
            wavs, sr = model.generate_voice_design(text=t, language='English', instruct=look)
            sf.write(f'{OUT}/{name}-{k}.wav', wavs[0], sr)
            print(name, k, flush=True)
