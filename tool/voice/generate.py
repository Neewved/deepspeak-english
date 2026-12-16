"""Records the app's own lines with a natural voice, checks each one by ear.

    python tool/voice/generate.py ENGINE KIND SHARD SHARDS OUT_DIR

ENGINE is kokoro, chatterbox, qwen (clone of REF), qwen-custom (preset
SPEAKER with an energetic instruction) or orpheus (Orpheus 3B, VOICE), KIND is lines, words or paras (from
tool/voice/texts.json, written by tool/voice/dump_texts_test.dart). Each
line is spoken, then Whisper listens to it: when it hears different words,
the line is spoken again (other seed, a little slower) and the best take is
kept. Writes OUT_DIR/KIND-SHARD.json with, for every text, the wav file, the
word start times (ms) and how many words Whisper got wrong.
"""
import difflib
import json
import os
import re
import sys
import time

import numpy as np
import soundfile as sf

sys.path.insert(0, os.path.dirname(__file__))
from norm import normalize_words  # noqa: E402

ENGINE, KIND, SHARD, SHARDS, OUT = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
SR = 24000
VOICE = os.environ.get('VOICE', 'am_michael')
EXAGGERATION = float(os.environ.get('EXAGGERATION', '0.7'))
CFG = float(os.environ.get('CFG', '0.4'))

items = json.load(open('tool/voice/texts.json'))[KIND]
mine = [it for i, it in enumerate(items) if i % SHARDS == SHARD]
# ONLY: a JSON list of texts to record again (names Whisper heard wrong the
# first time). The texts go in the prompt so Whisper knows how to spell them.
ONLY = os.environ.get('ONLY')
if ONLY:
    want_texts = set(json.load(open(ONLY)))
    mine = [it for it in items if it[0] in want_texts]
TAG = 'fix' if ONLY else str(SHARD)
os.makedirs(f'{OUT}/wav', exist_ok=True)


def say_kokoro():
    from kokoro import KPipeline
    pipe = KPipeline(lang_code=VOICE[0])

    def say(text, attempt):
        speed = [1.0, 0.95, 0.9][min(attempt, 2)]
        parts = [r.audio.numpy() for r in pipe(text, voice=VOICE, speed=speed)]
        return np.concatenate(parts) if parts else np.zeros(1, np.float32)
    return say


def say_chatterbox():
    import torch
    import torchaudio.functional as F
    from chatterbox.tts import ChatterboxTTS
    model = ChatterboxTTS.from_pretrained(device='cpu')
    ref = os.environ.get('VOICE_REF')

    def say(text, attempt):
        torch.manual_seed(1000 + attempt)
        ex = max(0.4, EXAGGERATION - 0.1 * attempt)
        wav = model.generate(text, exaggeration=ex, cfg_weight=CFG,
                             audio_prompt_path=ref or None)
        if model.sr != SR:
            wav = F.resample(wav, model.sr, SR)
        return wav.squeeze(0).numpy()
    return say


def say_qwen():
    """Qwen3-TTS (Apache 2.0): the Base model clones one designed reference
    voice (REF, a wav with a .txt beside it) so every line sounds the same."""
    import torch
    import torchaudio.functional as F
    from qwen_tts import Qwen3TTSModel
    torch.set_num_threads(os.cpu_count())
    model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-Base',
                                          device_map='cpu', dtype=torch.float32)
    ref = os.environ['REF']
    prompt = model.create_voice_clone_prompt(
        ref_audio=ref, ref_text=open(ref[:-4] + '.txt').read().strip())

    def say(text, attempt):
        torch.manual_seed(1000 + attempt)
        wavs, sr = model.generate_voice_clone(text=text, language='English',
                                              voice_clone_prompt=prompt, max_new_tokens=2048)
        w = torch.as_tensor(wavs[0], dtype=torch.float32)
        if sr != SR:
            w = F.resample(w, sr, SR)
        return w.numpy()
    return say


ENERGY = ('He is full of energy and passion, like an inspiring English coach talking to a room of '
          'students he loves: animated and enthusiastic, a wide, lively melody that rises and '
          'falls, strong stress on the important words, real surprise and joy in the story, '
          'questions that truly sound like questions, answers said with big conviction, '
          'short dramatic pauses before key words, a confident medium pace.')


def say_qwen_custom():
    """Qwen3-TTS preset speaker (SPEAKER, default Ryan): one fixed voice,
    told to read with energy (the user picked this in voice lab 5)."""
    import torch
    import torchaudio.functional as F
    from qwen_tts import Qwen3TTSModel
    torch.set_num_threads(os.cpu_count())
    model = Qwen3TTSModel.from_pretrained('Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice',
                                          device_map='cpu', dtype=torch.float32)
    speaker = os.environ.get('SPEAKER', 'Ryan')

    def say(text, attempt):
        torch.manual_seed(7 + attempt)
        wavs, sr = model.generate_custom_voice(
            text=text, language='English', speaker=speaker,
            instruct='Speak with great energy and passion. ' + ENERGY)
        w = torch.as_tensor(wavs[0], dtype=torch.float32)
        if sr != SR:
            w = F.resample(w, sr, SR)
        return w.numpy()
    return say


def say_orpheus():
    """Orpheus 3B (llama.cpp on the CPU), preset VOICE (dan in voice lab 5).
    Each try samples anew, so a take Whisper finds wrong comes out different."""
    from orpheus_cpp import OrpheusCpp
    tts = OrpheusCpp(lang='en', n_threads=os.cpu_count(), verbose=False)
    voice = os.environ.get('VOICE', 'dan')

    def say(text, attempt):
        sr, a = tts.tts(text, options={'voice_id': voice, 'max_tokens': 6000})
        assert sr == SR
        return a.squeeze().astype(np.float32) / 32768
    return say


say = {'kokoro': say_kokoro, 'chatterbox': say_chatterbox, 'qwen': say_qwen,
       'qwen-custom': say_qwen_custom, 'orpheus': say_orpheus}[ENGINE]()

from faster_whisper import WhisperModel  # noqa: E402
asr = WhisperModel('small.en', device='cpu', compute_type='int8',
                   cpu_threads=os.cpu_count())


def to16k(a):
    """The take as 16 kHz samples for Whisper, so it needs no audio decoder
    (qwen-tts pins a PyAV that faster-whisper's decoder can't open)."""
    from scipy.signal import resample_poly
    return resample_poly(np.asarray(a, dtype=np.float32), 2, 3).astype(np.float32)


def trim(a):
    """Cuts silence at both ends, keeping 60 ms."""
    loud = np.where(np.abs(a) > 0.01)[0]
    if len(loud) == 0:
        return a
    pad = int(0.06 * SR)
    return a[max(0, loud[0] - pad):min(len(a), loud[-1] + pad)]


def listen(a, want, text):
    """Word start times (ms) for the key's words, and the share heard wrong."""
    segs, _ = asr.transcribe(to16k(a), language='en', beam_size=5,
                             word_timestamps=True, vad_filter=False,
                             initial_prompt=text if (ONLY or KIND == 'paras' or ENGINE.startswith('qwen') or ENGINE == 'orpheus') else None)
    heard = [(n, int(w.start * 1000)) for s in segs for w in (s.words or [])
             for n in normalize_words(w.word)]
    hw = [w for w, _ in heard]
    sm = difflib.SequenceMatcher(a=want, b=hw, autojunk=False)
    times = [None] * len(want)
    for blk in sm.get_matching_blocks():
        for k in range(blk.size):
            times[blk.a + k] = heard[blk.b + k][1]
    # Words Whisper missed: spread them between their neighbours.
    total = int(len(a) / SR * 1000)
    known = [(i, t) for i, t in enumerate(times) if t is not None]
    if not known:
        step = total / max(1, len(want))
        times = [int(i * step) for i in range(len(want))]
    else:
        for i in range(len(want)):
            if times[i] is not None:
                continue
            before = max([k for k in known if k[0] < i], default=(-1, 0))
            after = min([k for k in known if k[0] > i], default=(len(want), total))
            frac = (i - before[0]) / (after[0] - before[0])
            times[i] = int(before[1] + frac * (after[1] - before[1]))
    for i in range(1, len(times)):
        times[i] = max(times[i], times[i - 1])
    ops = [op for op in sm.get_opcodes() if op[0] != 'equal']
    wrong = sum(max(i2 - i1, j2 - j1) for _, i1, i2, j1, j2 in ops)
    return times, wrong / max(1, len(want))


PAUSE = np.zeros(int(0.32 * SR), np.float32)


def chunks(text, limit=330 if ENGINE != 'orpheus' else 420):
    """A long paragraph in two parts that each end at a sentence, as even as
    possible, so that no part runs past what the model reads well in one go."""
    sents = [x for x in re.split(r'(?<=[.!?])\s+|(?<=[.!?]["\u201d\'])\s+', text) if x]
    if len(text) <= limit or len(sents) < 2:
        return [text]
    best = min(range(1, len(sents)),
               key=lambda k: max(len(' '.join(sents[:k])), len(' '.join(sents[k:]))))
    return [' '.join(sents[:best]), ' '.join(sents[best:])]


def read(text, attempt):
    """The whole text in one take; a long paragraph as a few takes in the
    same voice and mood, joined with a short breath between them."""
    parts = chunks(text) if KIND == 'paras' and not ENGINE.startswith('qwen') else [text]
    audio = []
    for k, part in enumerate(parts):
        if k:
            audio.append(PAUSE)
        audio.append(trim(say(part, attempt).astype(np.float32)))
    return np.concatenate(audio)


out = {}
t0 = time.time()
for n, (text, key) in enumerate(mine):
    want = key.split(' ')
    best = None
    tries = 1 if KIND == 'words' else (5 if ONLY else 3)
    for attempt in range(tries):
        a = read(text, attempt)
        if KIND == 'words':
            step = len(a) / SR * 1000 / max(1, len(want))
            times, err = [int(i * step) for i in range(len(want))], 0.0
        else:
            times, err = listen(a, want, text)
        if best is None or err < best[2]:
            best = (a, times, err)
        if err <= 0.05:
            break
    a, times, err = best
    name = f'{KIND}-{TAG}-{n}.wav'
    sf.write(f'{OUT}/wav/{name}', a, SR)
    out[text] = {'key': key, 'wav': name, 'words': times, 'err': round(err, 3)}
    if n % 25 == 0:
        print(f'{n}/{len(mine)} {time.time() - t0:.0f}s err={err:.2f} {text[:60]}', flush=True)
json.dump(out, open(f'{OUT}/{KIND}-{TAG}.json', 'w'), ensure_ascii=False)
bad = [t for t, v in out.items() if v['err'] > 0.2]
print(f'done {len(out)} in {time.time() - t0:.0f}s, {len(bad)} still off:', bad[:20])
