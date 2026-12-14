"""Translates tool/mt_sentences.json (English sentences) into Vietnamese.

    python tool/translate.py <sentences.json> <model> <shard> <shards> <out.json> [sample]

Runs on GitHub Actions (see .github/workflows/translate.yml). With sample > 0
only that many evenly spread sentences are translated, to compare models.
Output: {"model": ..., "vi": {english: vietnamese}}.
"""
import json
import os
import sys
import time

import torch
from transformers import AutoModelForSeq2SeqLM, AutoTokenizer

MODELS = {
    'vinai': 'vinai/vinai-translate-en2vi-v2',
    'envit5': 'VietAI/envit5-translation',
    'nllb600': 'facebook/nllb-200-distilled-600M',
    'nllb1.3': 'facebook/nllb-200-distilled-1.3B',
    'opus': 'Helsinki-NLP/opus-mt-en-vi',
}


def main():
    src, key, shard, shards, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
    sample = int(sys.argv[6]) if len(sys.argv) > 6 and sys.argv[6] else 0
    items = json.load(open(src))
    if sample:
        step = max(1, len(items) // sample)
        items = items[::step][:sample]
    items = [s for i, s in enumerate(sorted(items, key=len)) if i % shards == shard]
    torch.set_num_threads(os.cpu_count() or 4)
    name = MODELS[key]
    kw = {}
    if key == 'vinai':
        kw['src_lang'] = 'en_XX'
    if key.startswith('nllb'):
        kw['src_lang'] = 'eng_Latn'
    tok = AutoTokenizer.from_pretrained(name, **kw)
    model = AutoModelForSeq2SeqLM.from_pretrained(name).eval()
    gen = {'num_beams': 4, 'max_new_tokens': 256}
    if key == 'vinai':
        gen['decoder_start_token_id'] = tok.convert_tokens_to_ids('vi_VN')
    if key.startswith('nllb'):
        gen['forced_bos_token_id'] = tok.convert_tokens_to_ids('vie_Latn')
    res = {}
    t0 = time.time()
    batch = 24
    for i in range(0, len(items), batch):
        chunk = items[i:i + batch]
        inp = ['en: ' + s for s in chunk] if key == 'envit5' else chunk
        enc = tok(inp, return_tensors='pt', padding=True, truncation=True, max_length=256)
        with torch.no_grad():
            ids = model.generate(**enc, **gen)
        dec = tok.batch_decode(ids, skip_special_tokens=True)
        for s, v in zip(chunk, dec):
            v = v.strip()
            if key == 'envit5' and v.lower().startswith('vi:'):
                v = v[3:].strip()
            res[s] = v
        if (i // batch) % 20 == 0:
            done = i + len(chunk)
            print(f'{done}/{len(items)} in {time.time() - t0:.0f}s', flush=True)
    json.dump({'model': name, 'vi': res}, open(out, 'w'), ensure_ascii=False)
    print(f'done {len(res)} in {time.time() - t0:.0f}s')


if __name__ == '__main__':
    main()
