"""A stronger take on the warm British storyteller (voice 5), kept the same
across many lines: Qwen3-TTS VoiceDesign makes one reference clip from a
description, then the Base model clones that clip for every text.

    python tool/voice/lab4.py VARIANT OUT_DIR

Writes OUT_DIR/VARIANT-ref.wav (+ .txt with the reference text) and the
lab texts read in that voice.
"""
import gc
import json
import sys

import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

VARIANT, OUT = sys.argv[1], sys.argv[2]
torch.set_num_threads(4)
BASE = ('A middle-aged Englishman from southern England with a warm, slightly husky voice '
        'and a gentle dry wit, telling a story in a natural, sincere, conversational way, '
        'clear words, natural rhythm and natural pauses. ')
LOOKS = {
    'strong': BASE + ('His voice is fuller and stronger than usual: a rich, resonant baritone '
                      'with firm breath support, confident and energetic, with real conviction '
                      'and feeling, at a medium pace.'),
    'power': BASE + ('He speaks with power and passion, like an inspiring speaker on stage: a '
                     'deep, resonant chest voice, strong and lively, rising with excitement on '
                     'the important words, yet still warm and friendly, at a medium pace.'),
    'deep': BASE + ('His voice is deep, strong and commanding yet kind, like a seasoned stage '
                    'actor reading to an audience: full, round and resonant, expressive and '
                    'vivid, at a relaxed medium pace.'),
}
REF_TEXT = ("You know what? Some days are hard. But listen to me. You can do this! "
            "Take one small step, and then another one. And before you know it, you're there. "
            "That's the secret. Really, that's all it is.")
texts = json.load(open('tool/voice/lab2_texts.json'))
texts = {k: texts[k] for k in ['tree', 'ministory']}

design = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign',
                                       device_map='cpu', dtype=torch.float32)
torch.manual_seed(7)
ref, sr = design.generate_voice_design(text=REF_TEXT, language='English',
                                       instruct=LOOKS[VARIANT])
sf.write(f'{OUT}/q5-{VARIANT}-ref.wav', ref[0], sr)
open(f'{OUT}/q5-{VARIANT}-ref.txt', 'w').write(REF_TEXT)
print('reference done', flush=True)
del design
gc.collect()

base = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-Base',
                                     device_map='cpu', dtype=torch.float32)
prompt = base.create_voice_clone_prompt(ref_audio=(ref[0], sr), ref_text=REF_TEXT)
for k, t in texts.items():
    torch.manual_seed(11)
    wavs, sr2 = base.generate_voice_clone(text=t, language='English',
                                          voice_clone_prompt=prompt, max_new_tokens=2048)
    sf.write(f'{OUT}/q5-{VARIANT}-{k}.wav', wavs[0], sr2)
    print(k, 'done', flush=True)
