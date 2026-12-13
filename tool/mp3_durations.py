#!/usr/bin/env python3
"""Estimates mp3 lengths without downloading whole files.

Usage: python3 -I tool/mp3_durations.py FILELIST OUT_JSON

Reads the ID3 header and first MPEG frame of each mp3 in the source repo
through HTTP range requests, then uses the Xing/VBRI frame count when present
or the file size and bitrate otherwise.
"""

import json
import struct
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote

RAW = 'https://raw.githubusercontent.com/khaitq28/English-AJ-Hoge/master/'

BITRATES = {
    (1, 1): [0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448],
    (1, 2): [0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
    (1, 3): [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
    (2, 1): [0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256],
    (2, 2): [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
    (2, 3): [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
}
RATES = {1: [44100, 48000, 32000], 2: [22050, 24000, 16000], 25: [11025, 12000, 8000]}


def fetch(path, start, end):
    req = urllib.request.Request(RAW + quote(path), headers={'Range': f'bytes={start}-{end}'})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def duration(path, size):
    head = fetch(path, 0, 65535)
    off = 0
    if head[:3] == b'ID3':
        b = head[6:10]
        off = 10 + ((b[0] << 21) | (b[1] << 14) | (b[2] << 7) | b[3])
        if head[5] & 0x10:
            off += 10
        if off + 4096 > len(head):
            head = fetch(path, off, off + 65535)
            base = off
        else:
            base = 0
    else:
        base = 0
    buf = head
    i = off - base
    while i + 4 < len(buf):
        if buf[i] == 0xFF and (buf[i + 1] & 0xE0) == 0xE0:
            h = struct.unpack('>I', buf[i:i + 4])[0]
            ver_bits = (h >> 19) & 3
            layer_bits = (h >> 17) & 3
            br_idx = (h >> 12) & 15
            sr_idx = (h >> 10) & 3
            if ver_bits != 1 and layer_bits != 0 and br_idx not in (0, 15) and sr_idx != 3:
                ver = {3: 1, 2: 2, 0: 25}[ver_bits]
                layer = 4 - layer_bits
                kbps = BITRATES[(1 if ver == 1 else 2, layer)][br_idx]
                rate = RATES[ver][sr_idx]
                mono = ((h >> 6) & 3) == 3
                spf = 384 if layer == 1 else (1152 if ver == 1 or layer == 2 else 576)
                side = (17 if mono else 32) if ver == 1 else (9 if mono else 17)
                for pos in (i + 4 + side, i + 36):
                    tag = buf[pos:pos + 4]
                    if tag in (b'Xing', b'Info'):
                        flags = struct.unpack('>I', buf[pos + 4:pos + 8])[0]
                        if flags & 1:
                            frames = struct.unpack('>I', buf[pos + 8:pos + 12])[0]
                            return frames * spf / rate
                    if tag == b'VBRI':
                        frames = struct.unpack('>I', buf[pos + 14:pos + 18])[0]
                        return frames * spf / rate
                audio = size - (base + i)
                return audio * 8 / (kbps * 1000)
        i += 1
    return None


def main():
    filelist, out = sys.argv[1:3]
    jobs = []
    for ln in open(filelist, encoding='utf-8'):
        meta, path = ln.rstrip('\n').split('\t', 1)
        if path.lower().endswith('.mp3') and '__MACOSX' not in path and 'AllConversations' not in path:
            jobs.append((path, int(meta.split()[3])))
    try:
        done = json.load(open(out))
    except FileNotFoundError:
        done = {}
    todo = [j for j in jobs if j[0] not in done]

    def run(job):
        try:
            return job[0], duration(*job)
        except Exception as e:  # noqa: BLE001
            print('fail', job[0], e, file=sys.stderr)
            return job[0], None

    with ThreadPoolExecutor(8) as ex:
        for path, secs in ex.map(run, todo):
            if secs:
                done[path] = round(secs, 1)
    json.dump(done, open(out, 'w'), indent=0, sort_keys=True)
    print(len(done), 'of', len(jobs))


if __name__ == '__main__':
    main()
