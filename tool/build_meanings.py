"""Builds assets/vi.json (Vietnamese meanings) from translation runs.

    python -I tool/build_meanings.py <dir with out-*.json> assets/vi.json

Input files are written by tool/translate.py. Keys are key() of the English
sentence, the same as Meanings.key in lib/services/meanings.dart.
"""
import glob
import json
import re
import sys


def key(s):
    s = s.lower().replace('’', "'")
    s = re.sub(r"[^a-z0-9' ]+", ' ', s)
    return re.sub(r'\s+', ' ', s).strip()


def clean(en, vi):
    vi = re.sub(r'\s+', ' ', vi).strip()
    if not vi or key(vi) == key(en):
        return None
    # Runaway repetition from the model: drop it.
    w = vi.split()
    if len(w) > 3 * len(en.split()) + 10:
        return None
    return vi


def main():
    src, out = sys.argv[1], sys.argv[2]
    vi = {}
    for f in sorted(glob.glob(f'{src}/**/out-*.json', recursive=True)):
        for en, v in json.load(open(f))['vi'].items():
            v = clean(en, v)
            k = key(en)
            if v and k:
                vi[k] = v
    json.dump(dict(sorted(vi.items())), open(out, 'w'), ensure_ascii=False,
              separators=(',', ':'))
    print(f'{len(vi)} meanings')


if __name__ == '__main__':
    main()
