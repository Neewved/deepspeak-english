"""Transcribe AJ Hoge recordings with faster-whisper, one shard per CI job.

usage: python tool/transcribe.py MANIFEST SHARD OUT_DIR

Each manifest entry: {id, url, seconds, model, shard}. For every track of the
shard this downloads the mp3, transcribes it with word timestamps and writes
OUT_DIR/<id>.json: {id, model, seconds, took, segments:[[startMs,endMs,text]],
words:[[word,startMs,endMs]]}. A failed track is logged and skipped.
"""
import json
import os
import re
import subprocess
import sys
import time

from faster_whisper import WhisperModel


def safe(name):
    return re.sub(r'[^A-Za-z0-9_-]+', '_', name)


def main():
    manifest, shard, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    os.makedirs(out, exist_ok=True)
    items = json.load(open(manifest))
    only = os.environ.get('ONLY_MODEL')  # re-run just the tracks of this model
    if only:
        picked = sorted((i for i in items if i['model'] == only),
                        key=lambda i: -i['seconds'])
        n = int(os.environ.get('SHARDS', '20'))
        # Snake order keeps the shards' total length even.
        items = [i for k, i in enumerate(picked)
                 if (k % (2 * n) if k % (2 * n) < n else 2 * n - 1 - k % (2 * n)) == shard]
        for i in items:
            i['model'] = os.environ.get('MODEL') or i['model']
    else:
        items = [i for i in items if i['shard'] == shard]
    print(f'shard {shard}: {len(items)} tracks, '
          f'{sum(i["seconds"] for i in items) / 3600:.1f} h', flush=True)
    models = {}
    failed = []
    for n, it in enumerate(items, 1):
        dest = os.path.join(out, safe(it['id']) + '.json')
        if os.path.exists(dest):
            continue
        mp3 = '/tmp/track.mp3'
        try:
            subprocess.run(['curl', '-sSfL', '--retry', '5', '--retry-delay',
                            '5', '-o', mp3, it['url']], check=True)
            name = it['model']
            if name not in models:
                models[name] = WhisperModel(name, device='cpu',
                                            compute_type='int8',
                                            cpu_threads=os.cpu_count())
            t0 = time.time()
            segs, _ = models[name].transcribe(
                mp3, language='en', beam_size=5 if name != 'tiny.en' else 1,
                word_timestamps=True, vad_filter=True,
                condition_on_previous_text=False)
            segments, words = [], []
            for s in segs:
                segments.append([round(s.start * 1000), round(s.end * 1000),
                                 s.text.strip()])
                for w in s.words or []:
                    words.append([w.word.strip(), round(w.start * 1000),
                                  round(w.end * 1000)])
            took = time.time() - t0
            json.dump({'id': it['id'], 'model': name,
                       'seconds': it['seconds'], 'took': round(took, 1),
                       'segments': segments, 'words': words},
                      open(dest, 'w'), ensure_ascii=False)
            print(f'[{n}/{len(items)}] {it["id"]} {it["seconds"]:.0f}s audio '
                  f'in {took:.0f}s ({len(words)} words)', flush=True)
        except Exception as e:  # keep going; the merge step reports gaps
            failed.append(it['id'])
            print(f'FAILED {it["id"]}: {e}', flush=True)
    if failed:
        json.dump(failed, open(os.path.join(out, '_failed.json'), 'w'))
    print(f'done, {len(failed)} failed', flush=True)


if __name__ == '__main__':
    main()
