"""Turns faster-whisper output into sentence cues for build_ajhoge.py.

Tracks with a PDF transcript keep their text: each PDF sentence gets the
start and end time of the recognised words it matches. Tracks without one
get the recognised text itself, grouped into sentences and paragraphs.
"""
import difflib
import glob
import json
import os
import re

TOK = re.compile(r"[a-z0-9']+")


def toks(s):
    return TOK.findall(s.lower().replace('’', "'"))


RANK = {'tiny.en': 1, 'base.en': 2, 'small.en': 3, 'medium.en': 4}


def load(asr_dir):
    out = {}
    if not asr_dir:
        return out
    for p in glob.glob(os.path.join(asr_dir, '**', '*.json'), recursive=True):
        if os.path.basename(p).startswith('_'):
            continue
        d = json.load(open(p))
        if not d.get('words'):
            continue
        # The same track may have been heard by several models: keep the best.
        old = out.get(d['id'])
        if old is None or RANK.get(d.get('model'), 0) >= RANK.get(old.get('model'), 0):
            out[d['id']] = d
    return out


def _expand(words):
    """Whisper words -> (token, startMs, endMs) per token."""
    out = []
    for w, s, e in words:
        for t in toks(w):
            out.append((t, s, e))
    return out


def asr_sentences(words, max_words=40):
    """Groups recognised words into sentences: (startMs, endMs, text)."""
    sents, cur = [], []
    for i, (w, s, e) in enumerate(words):
        if not w:
            continue
        gap = s - cur[-1][2] if cur else 0
        if cur and (gap > 1500 or (len(cur) >= max_words and gap > 300)):
            sents.append(cur)
            cur = []
        cur.append((w, s, e))
        if re.search(r'[.!?]["”]?$', w) and not re.fullmatch(r'(Mr|Mrs|Ms|Dr|St)\.', w):
            sents.append(cur)
            cur = []
    if cur:
        sents.append(cur)
    out = []
    for c in sents:
        text = ' '.join(w for w, _, _ in c).strip()
        text = re.sub(r'\s+([,.!?])', r'\1', text)
        if toks(text):
            out.append((c[0][1], c[-1][2], text))
    return out


def asr_paragraphs(sents, per_para=6):
    paras, cur = [], []
    for i, (s, e, t) in enumerate(sents):
        if cur and (len(cur) >= per_para or s - sents[i - 1][1] > 2500):
            paras.append(' '.join(cur))
            cur = []
        cur.append(t)
    if cur:
        paras.append(' '.join(cur))
    return paras


def align(sentence_texts, words, total_ms=None):
    """Times for every sentence: list of [startMs, endMs, text] in order.

    Sentences that match enough recognised words take those words' times;
    the rest share the time between their matched neighbours by length.
    Returns [] when too little matches to trust the timing at all."""
    a, owner = [], []
    for k, s in enumerate(sentence_texts):
        for t in toks(s):
            a.append(t)
            owner.append(k)
    b = _expand(words)
    if not a or not b:
        return []
    sm = difflib.SequenceMatcher(None, a, [t for t, _, _ in b], autojunk=False)
    hit = {}
    for blk in sm.get_matching_blocks():
        for j in range(blk.size):
            hit[blk.a + j] = blk.b + j
    if len(hit) < 0.4 * len(a):
        return []
    per = {}
    for ai, bi in hit.items():
        per.setdefault(owner[ai], []).append((ai, bi))
    first_tok, count = {}, {}
    for ai, k in enumerate(owner):
        first_tok.setdefault(k, ai)
        count[k] = count.get(k, 0) + 1
    n_s = len(sentence_texts)
    times = [None] * n_s
    for k in range(n_s):
        m = sorted(per.get(k, []))
        n = count.get(k, 0)
        if not m or len(m) < max(2, 0.5 * n):
            continue
        (a0, b0), (a1, b1) = m[0], m[-1]
        start = b[b0][1] - 250 * (a0 - first_tok[k])
        end = b[b1][2] + 250 * (first_tok[k] + n - 1 - a1)
        times[k] = [max(0, start - 120), end + 200]
    # Matched sentences must run forward in time; drop any that go back.
    last = -1
    for k in range(n_s):
        if times[k] is None:
            continue
        if times[k][0] < last - 1000:
            times[k] = None
            continue
        last = times[k][0]
    end_all = total_ms or b[-1][2] + 500
    k = 0
    while k < n_s:
        if times[k] is not None:
            k += 1
            continue
        j = k
        while j < n_s and times[j] is None:
            j += 1
        lo = times[k - 1][1] if k > 0 else 0
        hi = times[j][0] if j < n_s else end_all
        w = [max(1, count.get(x, 1)) for x in range(k, j)]
        span = max(0, hi - lo)
        t = lo
        for x, wx in zip(range(k, j), w):
            d = span * wx / sum(w)
            times[x] = [round(t), round(t + d)]
            t += d
        k = j
    cues = [[times[k][0], times[k][1], s] for k, s in enumerate(sentence_texts)]
    # Starts never go back. A sentence the speaker skipped ends up with no
    # time of its own (start == end); the app reads it with the phone voice.
    for i in range(1, len(cues)):
        cues[i][0] = max(cues[i][0], cues[i - 1][0])
        cues[i][1] = max(cues[i][1], cues[i][0])
    for i in range(len(cues) - 1):
        if cues[i][1] > cues[i + 1][0]:
            cues[i][1] = max(cues[i][0], cues[i + 1][0])
    return cues
