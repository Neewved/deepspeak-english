"""Builds assets/ipa.json: American IPA for every English word in the app.

    python tool/build_ipa.py      (needs misaki, phonemizer, espeakng_loader)

Words come from the built-in lessons, the AJ Hoge transcripts, the dictionary
and tool/voice/texts.json. Pronunciations come from misaki's US dictionaries
(gold, then silver), written the way Vietnamese learners know from the
Cambridge dictionary: /ˈlɪs.ən/ style stress before the syllable, long vowels
marked, r-coloured vowels as ɚ and ɝ, flap t as t̬. Words missing from both
(names, rare words) are spelled by espeak-ng.
"""
import json
import os
import re

import misaki
import espeakng_loader
from phonemizer.backend.espeak.wrapper import EspeakWrapper

EspeakWrapper.set_library(espeakng_loader.get_library_path())
EspeakWrapper.set_data_path(espeakng_loader.get_data_path())
from phonemizer import phonemize  # noqa: E402

data = os.path.join(os.path.dirname(misaki.__file__), 'data')
gold = json.load(open(f'{data}/us_gold.json'))
silver = json.load(open(f'{data}/us_silver.json'))

SKIP_KEYS = {'id', 'url', 'source', 'bytes', 'seconds', 'kind', 'level', 'type', 'tense'}
TOKEN = re.compile(r"^[A-Za-z]+(?:'[A-Za-z]+)*$")


def walk(x, out, key=''):
    if key in SKIP_KEYS or key.endswith('Vi'):
        return
    if isinstance(x, str):
        for t in re.split(r"[\s.,!?;:\"“”()\[\]…—–/-]+", x):
            t = t.strip("'‘’").replace('’', "'")
            if TOKEN.match(t):
                out.add(t)
    elif isinstance(x, dict):
        for k, v in x.items():
            walk(v, out, k)
    elif isinstance(x, list):
        for v in x:
            walk(v, out, key)


words = set()
code_words = set()
for f in ['assets/lessons.json', 'assets/ajhoge.json', 'tool/voice/texts.json']:
    walk(json.load(open(f)), words)
d = json.load(open('assets/dict.json'))
words |= {w for w in d['w'] if TOKEN.match(w)}
words |= {w for w in d['f'] if TOKEN.match(w)}
# Words in the app's Dart code (games, minimal pairs, coach lines).
for root, _, files in os.walk('lib'):
    for f in files:
        if f.endswith('.dart'):
            for s in re.findall(r"'([^'\\]*(?:\\.[^'\\]*)*)'", open(os.path.join(root, f)).read()):
                if ' ' in s:  # sentences and phrases, not identifiers
                    walk(s.replace("\\'", "'"), code_words)

MAP = [('A', 'eɪ'), ('I', 'aɪ'), ('O', 'oʊ'), ('W', 'aʊ'), ('Y', 'ɔɪ'),
       ('ʤ', 'dʒ'), ('ʧ', 'tʃ'), ('ᵊ', 'ə'), ('ᵻ', 'ɪ'), ('ɾ', 't̬'), ('ʔ', 't')]
VOWELS = 'aeiouæɑɔəɛɜɪʊʌɚɝ'
ONSETS = {'pl', 'pr', 'bl', 'br', 'tr', 'dr', 'kl', 'kr', 'ɡl', 'ɡr', 'fl', 'fr',
          'θr', 'ʃr', 'sp', 'st', 'sk', 'sm', 'sn', 'sw', 'sl', 'spr', 'str',
          'skr', 'spl', 'tw', 'kw', 'dw', 'skw', 'pj', 'bj', 'fj', 'vj', 'kj',
          'mj', 'hj', 'nj', 'ɡw', 'θw', 'sj', 'tj', 'dj', 'lj'}


def from_misaki(p):
    p = p.replace('ɹ', 'r')
    # r-coloured vowels.
    p = re.sub(r'([ˈˌ]?)ɜr', lambda m: m.group(1) + 'ɝ', p)
    p = re.sub(r'([ˈˌ]?)ɜ', lambda m: m.group(1) + 'ɝ', p)
    p = re.sub(r'ər', 'ɚ', p)
    for a, b in MAP:
        p = p.replace(a, b)
    return p


def from_espeak(p):
    p = p.strip().replace(' ', '').replace('ɹ', 'r').replace('ɾ', 't̬')
    p = p.replace('ɜː', 'ɝ').replace('ɐ', 'ə').replace('ᵻ', 'ɪ').replace('ː', '')
    p = re.sub(r'əl$', 'əl', p)
    return p


def units(p):
    """Splits an IPA string into sounds (keeping t̬, tʃ, dʒ and diphthongs)."""
    out = []
    i = 0
    two = ('tʃ', 'dʒ', 'eɪ', 'aɪ', 'oʊ', 'aʊ', 'ɔɪ', 't̬')
    while i < len(p):
        if p[i:i + 2] in two:
            out.append(p[i:i + 2])
            i += 2
        else:
            out.append(p[i])
            i += 1
    return out


def is_vowel(u):
    return u[0] in VOWELS


def lengthen(us):
    """Marks long vowels the way Cambridge's US entries do: stressed i and u
    (misaki puts the stress mark right before its vowel), and ɑ, ɔ before
    anything but r."""
    out = []
    for k, u in enumerate(us):
        nxt = us[k + 1] if k + 1 < len(us) else None
        stressed = k > 0 and us[k - 1] in ('ˈ', 'ˌ')
        if u in ('i', 'u') and stressed:
            u += 'ː'
        elif u in ('ɑ', 'ɔ') and nxt != 'r':
            u += 'ː'
        out.append(u)
    vowels = [u for u in out if is_vowel(u)]
    if len(vowels) == 1 and vowels[0] in ('i', 'u'):
        i = out.index(vowels[0])
        out[i] += 'ː'
    return out


def move_stress(us):
    """Puts each stress mark before its syllable, not before its vowel."""
    res = []
    for u in us:
        if u in ('ˈ', 'ˌ'):
            # Count consonants right before; keep a legal onset only.
            j = len(res)
            while j > 0 and not is_vowel(res[j - 1]) and res[j - 1] not in ('ˈ', 'ˌ'):
                j -= 1
            cons = res[j:]
            if j == 0:
                take = len(cons)
            else:
                take = 0
                for n in range(min(3, len(cons)), 0, -1):
                    seg = ''.join(cons[-n:]).replace('t̬', 't')
                    if n == 1 or seg in ONSETS:
                        take = n
                        break
            res.insert(len(res) - take, u)
        else:
            res.append(u)
    return res


def ipa_for(word):
    return lookup(word) or by_suffix(word.lower())


VOICELESS = ('p', 't', 'k', 'f', 'θ')
SIBILANT = ('s', 'z', 'ʃ', 'ʒ', 'tʃ', 'dʒ')


def last_sound(p):
    us = [u for u in units(p) if u not in ('ˈ', 'ˌ', 'ː')]
    return us[-1] if us else ''


def by_suffix(w):
    """Plurals, possessives, -ed, -ing and short forms of a known word."""
    def base(*cands):
        for c in cands:
            if c and len(c) > 1:
                p = lookup(c)
                if p:
                    return p
        return None
    for tail, add in (("'ll", 'l'), ("'re", 'r'), ("'ve", 'v'), ("'d", 'd'), ("'m", 'm')):
        if w.endswith(tail):
            b = base(w[:-len(tail)])
            if b:
                return b + add
    if w.endswith("'s") or w.endswith('s'):
        stem = w[:-2] if w.endswith("'s") else w[:-1]
        cands = [stem]
        if w.endswith('ies'):
            cands.insert(0, w[:-3] + 'y')
        if w.endswith('es'):
            cands.append(w[:-2])
        b = base(*cands)
        if b:
            last = last_sound(b)
            if last in SIBILANT and not w.endswith("'s") and w.endswith('es') or (last in SIBILANT and w.endswith("'s")):
                return b + 'ɪz'
            return b + ('s' if last in VOICELESS else 'z')
    if w.endswith('ed'):
        b = base(w[:-2], w[:-1], w[:-3] if len(w) > 4 and w[-3] == w[-4] else None,
                 w[:-3] + 'y' if w.endswith('ied') else None)
        if b:
            last = last_sound(b)
            if last in ('t', 'd', 't̬'):
                return b + 'ɪd'
            return b + ('t' if last in VOICELESS + ('s', 'ʃ', 'tʃ') else 'd')
    if w.endswith('ing'):
        b = base(w[:-3], w[:-3] + 'e', w[:-4] if len(w) > 5 and w[-4] == w[-5] else None)
        if b:
            return b + 'ɪŋ'
    if w.endswith('ly'):
        b = base(w[:-2], w[:-3] + 'y' if w.endswith('ily') else None)
        if b:
            return b + 'li'
    return None


def lookup(word):
    lw = word.lower()
    for dic in (gold, silver):
        for key in (word, lw, lw.capitalize()):
            v = dic.get(key)
            if isinstance(v, dict):
                v = v.get('DEFAULT') or next(iter(v.values()))
            if v:
                us = units(from_misaki(v))
                us = move_stress(lengthen(us))
                s = ''.join(us)
                # Single-syllable words carry no stress mark in dictionaries.
                if sum(1 for u in us if is_vowel(u)) <= 1:
                    s = s.replace('ˈ', '').replace('ˌ', '')
                return s
    return None


# Code strings also hold identifiers: keep only real words from them.
words |= {w for w in code_words if lookup(w) or by_suffix(w.lower())}
out = {}
missing = []
for w in sorted(words, key=str.lower):
    k = w.lower()
    if k in out:
        continue
    p = ipa_for(w)
    if p:
        out[k] = p
    elif k not in missing:
        missing.append(k)
spoken = phonemize(missing, language='en-us', backend='espeak', with_stress=True,
                   preserve_punctuation=False, njobs=1) if missing else []
for k, p in zip(missing, spoken):
    us = move_stress(units(from_espeak(p)))
    p = ''.join(us)
    if sum(1 for u in us if is_vowel(u)) <= 1:
        p = p.replace('ˈ', '').replace('ˌ', '')
    if p:
        out[k] = p
# Vietnamese names in the built-in lessons, said the Vietnamese way.
out.update({k: v for k, v in {
    'thu': 'tuː', 'hoa': 'hwɑː', 'nam': 'nɑːm', 'minh': 'mɪŋ', 'anh': 'ɑːŋ',
    'lan': 'lɑːn', 'mai': 'maɪ', 'linh': 'lɪŋ', 'tuan': 'twɑːn', 'hung': 'hʊŋ',
    'trang': 'tʃɑːŋ', 'huong': 'hɯəŋ', 'duc': 'dʊk', 'long': 'lɔːŋ'}.items()
    if k in out})
json.dump(out, open('assets/ipa.json', 'w'), ensure_ascii=False, separators=(',', ':'), sort_keys=True)
print(len(out), 'words,', len(missing), 'from espeak:', missing[:80])
for w in ['listen', 'water', 'better', 'english', 'naturally', "don't", 'see', 'happy',
          'usually', 'powerfully', 'student', 'about', 'thu', 'hoa', 'speak', 'story',
          'computer', 'girl', 'car', 'father', 'thought', 'cup', 'again', 'easily']:
    print(w, out.get(w))
