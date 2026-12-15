"""Voice lab 5: livelier, more energetic readers (the user found voice 5 flat).

    python tool/voice/lab5.py ENGINE OUT_DIR

ENGINE design: Qwen3-TTS VoiceDesign, read directly (no clone), with an
energetic description. custom: Qwen3-TTS preset Ryan with an energetic
instruction. orpheus: Orpheus 3B (llama.cpp, CPU), voices leo, dan, zac.
"""
import json
import sys

import numpy as np
import soundfile as sf

ENGINE, OUT = sys.argv[1], sys.argv[2]
texts = json.load(open('tool/voice/lab2_texts.json'))
ENERGY = ('He is full of energy and passion, like an inspiring English coach talking to a room of '
          'students he loves: animated and enthusiastic, a wide, lively melody that rises and '
          'falls, strong stress on the important words, real surprise and joy in the story, '
          'questions that truly sound like questions, answers said with big conviction, '
          'short dramatic pauses before key words, a confident medium pace.')
if ENGINE in ('design', 'custom'):
    import torch
    from qwen_tts import Qwen3TTSModel
    torch.set_num_threads(4)
    if ENGINE == 'design':
        model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign',
                                              device_map='cpu', dtype=torch.float32)
        looks = {
            'design-british': ('A middle-aged Englishman from southern England with a warm, '
                               'rich, resonant voice. ' + ENERGY),
            'design-american': ('An American man in his forties with a big, warm, resonant '
                                'voice. ' + ENERGY),
        }
        for name, look in looks.items():
            for k, t in texts.items():
                torch.manual_seed(7)
                w, sr = model.generate_voice_design(text=t, language='English', instruct=look)
                sf.write(f'{OUT}/{name}-{k}.wav', w[0], sr)
                print(name, k, flush=True)
    else:
        model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice',
                                              device_map='cpu', dtype=torch.float32)
        for k, t in texts.items():
            torch.manual_seed(7)
            w, sr = model.generate_custom_voice(text=t, language='English', speaker='Ryan',
                                                instruct='Speak with great energy and passion. ' + ENERGY)
            sf.write(f'{OUT}/custom-ryan-{k}.wav', w[0], sr)
            print('ryan', k, flush=True)
else:
    from orpheus_cpp import OrpheusCpp
    tts = OrpheusCpp(lang='en', n_threads=4, verbose=False)
    for v in ['leo', 'dan', 'zac']:
        for k, t in texts.items():
            sr, a = tts.tts(t, options={'voice_id': v, 'max_tokens': 4096})
            sf.write(f'{OUT}/orpheus-{v}-{k}.wav', a.squeeze().astype(np.float32) / 32768, sr)
            print(v, k, flush=True)
