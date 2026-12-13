#!/usr/bin/env python3
"""Builds assets/ajhoge.json from a local copy of the English-AJ-Hoge material.

Usage:
  python3 -I tool/build_ajhoge.py SOURCE_DIR FILELIST DURATIONS OUT_JSON

SOURCE_DIR  checkout of github.com/khaitq28/English-AJ-Hoge (PDFs are enough)
FILELIST    output of `git ls-tree -r -l HEAD` in that checkout
DURATIONS   json {path: seconds} made by tool/mp3_durations.py
OUT_JSON    where to write the catalog

Audio is not copied: the app downloads each mp3 from the source repo when the
learner opens it. Only text (transcripts, glosses, mini-story Q&A) is bundled.
"""

import html
import json
import os
import re
import subprocess
import sys
import unicodedata
from collections import OrderedDict, defaultdict
from urllib.parse import quote

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asr_merge  # noqa: E402

RAW = 'https://raw.githubusercontent.com/khaitq28/English-AJ-Hoge/master/'

COURSES = [
    ('1 Original Effortless English Lessons', 'original', 'Original Effortless English',
     'Khóa gốc: truyện ngắn, từ vựng, mini-story hỏi đáp, góc nhìn và bình luận.'),
    ('2 Real English Effortless lesson', 'real', 'Real English',
     'Hội thoại thật giữa người bản xứ, tốc độ tự nhiên, nhiều cách nói đời thường.'),
    ('3 Flow English Lessons', 'flow', 'Flow English',
     'Bài đọc và truyện vui ngắn, nghe nhiều để nói trôi chảy.'),
    ('4 Business English Lessons', 'business', 'Business English',
     'Tiếng Anh cho công việc, thành công và tài chính.'),
    ('5 Power English Now', 'power', 'Power English Now',
     'Tâm lý học thành công: cảm xúc, niềm tin, thói quen, kèm mini-story và góc nhìn.'),
]

SKIP_PARTS = ('__MACOSX', '.DS_Store', 'AllConversations')
KIND_ORDER = {'main': 0, 'vocab': 1, 'ms': 2, 'commentary': 3, 'pov': 4, 'guide': 5}
KIND_VI = {
    'main': 'Bài chính', 'vocab': 'Từ vựng', 'ms': 'Mini-story',
    'commentary': 'Bình luận', 'pov': 'Góc nhìn (POV)', 'guide': 'Hướng dẫn',
}

STOP = set('''a an the and or but if then so of to in on at for with by from up down out over
about into as is are was were be been being am do does did doing have has had having i you he
she it we they me him her us them my your his its our their this that these those there here
what who whom which when where why how not no yes very just also too can could will would
shall should may might must one ok okay right well oh uh um yeah all some any more most
s t don didn doesn isn wasn aren weren won wouldn couldn shouldn ll re ve d m'''.split())


def kind_of(name):
    n = name.lower()
    if 'guide' in n:
        return 'guide'
    n = re.sub(r'^[\d\s_.-]*ms\s', 'x ', n)  # "MS Censorship" is Microsoft, not mini-story
    if 'vocab' in n:
        return 'vocab'
    if re.search(r'comm(entary|ent)?\b', n):
        return 'commentary'
    if 'pov' in n:
        return 'pov'
    if re.search(r'(mini[\s_-]?stor|mini-\.|(^|[\s_])msi*([\s_.-]|$))', n):
        return 'ms'
    return 'main'


def part_of(name):
    m = re.search(r'(?:ms|story)\s*-\s*([abc])\b', name.lower())
    if m:
        return m.group(1).upper()
    m = re.search(r'(?:ms|story)[\s_-]*([abc])\.(?:mp3|pdf)$', name.lower())
    return m.group(1).upper() if m else ''


def slug(s):
    s = unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode()
    return re.sub(r'[^a-z0-9]+', '-', s.lower()).strip('-')


def pretty(folder):
    s = re.sub(r'^[\d.]+[\s_-]*', '', folder)
    s = re.sub(r'(?<=[a-z])_s(?=_|$)', "'s", s).replace('_', ' ')
    s = re.sub(r'\blessons?\b', '', s, flags=re.I)
    s = re.sub(r'\bchpt\.?\s*', 'Chapter ', s, flags=re.I)
    s = re.sub(r'\s+', ' ', s).strip(' -')
    fixes = {'itro': 'Intro', 'Thougts Mastery': 'Thoughts Mastery', 'Superio Man': 'Superior Man',
             'Kazen': 'Kaizen', 'Leaders Make Mistake': 'Leaders Make Mistakes'}
    s = fixes.get(s, s)
    return ' '.join(w if w.isupper() or "'" in w[:2] else w[:1].upper() + w[1:] for w in s.split())


def order_key(folder):
    m = re.match(r'^(\d+)(?:\.(\d+))?', folder)
    if m:
        return (0, int(m.group(1)), int(m.group(2) or 0), folder.lower())
    return (1, 0, 0, folder.lower())


# ---------------------------------------------------------------- PDF text

NOISE = [
    r'^\s*Effortless English\s*$', r'Publish Date', r'All Sound \(Audio\) Archives',
    r'https?://\S+', r'www\.\S+', r'^\s*\d+\s*$', r'^\s*Page \d+', r'effortlessenglish',
    r'^\s*Copyright', r'^\s*©',
]


def pdf_words(path):
    """Pages of (xMin, yMin, xMax, yMax, word) from pdftotext -bbox."""
    out = subprocess.run(['pdftotext', '-bbox', path, '-'], capture_output=True, text=True).stdout
    pages = []
    for page in re.split(r'<page ', out)[1:]:
        ws = []
        for m in re.finditer(r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">(.*?)</word>', page):
            w = html.unescape(m.group(5))
            ws.append((float(m.group(1)), float(m.group(2)), float(m.group(3)), float(m.group(4)), w))
        pages.append(ws)
    return pages


def _lines(ws):
    """Groups words into visual lines, then into segments split by wide gaps."""
    rows = []
    for w in sorted(ws, key=lambda w: (round(w[1]), w[0])):
        if rows and abs(rows[-1][0] - w[1]) < 3:
            rows[-1][1].append(w)
        else:
            rows.append([w[1], [w]])
    segs = []
    for y, row in rows:
        row.sort(key=lambda w: w[0])
        cur = [row[0]]
        for w in row[1:]:
            if w[0] - cur[-1][2] > 14:
                segs.append((y, cur))
                cur = [w]
            else:
                cur.append(w)
        segs.append((y, cur))
    return segs


def split_columns(path):
    """Returns (main_lines, gloss_lines); '' marks a paragraph break."""
    pages = pdf_words(path)
    allsegs = [(_lines(ws)) for ws in pages]
    starts = defaultdict(int)
    total = 0
    for segs in allsegs:
        for y, seg in segs:
            total += 1
            starts[round(seg[0][0] / 4)] += 1
    split = None
    best = 0
    for k, n in starts.items():
        x = k * 4
        if 120 <= x <= 330:
            n2 = n + starts.get(k - 1, 0) + starts.get(k + 1, 0)
            if n2 > best:
                split, best = x - 6, n2
    if split is None or best < max(6, total * 0.25):
        split = None
    main, gloss = [], []
    for segs in allsegs:
        mrows, grows = [], []
        for y, seg in segs:
            text = ' '.join(w[4] for w in seg)
            x0, x1 = seg[0][0], seg[-1][2]
            if split is not None and x1 <= split + 4 and x0 < split - 20:
                grows.append((y, text, seg[-1][3] - seg[0][1]))
            else:
                mrows.append((y, text, seg[-1][3] - seg[0][1]))
        for rows, out in ((mrows, main), (grows, gloss)):
            rows.sort()
            gaps = sorted(b[0] - a[0] for a, b in zip(rows, rows[1:]) if b[0] > a[0])
            step = gaps[len(gaps) // 3] if gaps else 14
            prev = None
            for y, text, h in rows:
                if prev is not None and y - prev > step * 1.45:
                    out.append('')
                out.append(text)
                prev = y
            out.append('')
    return main, gloss


def clean_lines(lines):
    out = []
    for ln in lines:
        s = ln.strip()
        if any(re.search(p, s, flags=re.I) for p in NOISE):
            s = re.sub(r'https?://\S+|www\.\S+', '', s).strip()
            if not s or re.search(r'Effortless English\s*$|Publish Date|Archives|^\d+$|Page \d+', s, re.I):
                continue
        out.append(s)
    return out


def paragraphs_from(lines):
    paras, cur = [], []
    for s in lines:
        if not s:
            if cur:
                paras.append(cur)
                cur = []
            continue
        cur.append(s)
    if cur:
        paras.append(cur)
    result = []
    for p in paras:
        text = ''
        for s in p:
            if text.endswith('-') and not text.endswith(' -') and s[:1].islower():
                text = text[:-1] + s
            elif text:
                text += ' ' + s
            else:
                text = s
        text = re.sub(r'\s+', ' ', text).strip()
        text = text.replace('‐', '-').replace('‑', '-')
        if text and not re.fullmatch(r'[*\s]+', text):
            result.append(text)
    return result


def merge_short(paras):
    """PDF line breaks often split one paragraph; join fragments that do not end a sentence."""
    out = []
    for p in paras:
        if out and not re.search(r'[.!?"”’)\]:]$', out[-1]) and p[:1].islower():
            out[-1] += ' ' + p
        else:
            out.append(p)
    return out


def parse_glosses(lines):
    entries, cur = [], ''
    stop = False
    for s in lines:
        if not s:
            if cur:
                entries.append(cur)
                cur = ''
            continue
        if re.match(r'^(past tense|verb forms|present tense)', s, re.I):
            stop = True
        if stop:
            continue
        if re.match(r'^[A-Za-z’\'][^:]{0,45}:\s', s):
            if cur:
                entries.append(cur)
            cur = s
        elif cur:
            cur += (' ' if not cur.endswith('-') else '') + s if not cur.endswith('-') else cur[:-1] + s
    if cur:
        entries.append(cur)
    vocab = []
    seen = set()
    for e in entries:
        m = re.match(r'^([^:]{1,45}):\s*(.+)$', e)
        if not m:
            continue
        phrase = m.group(1).strip().strip('"“”')
        meaning = re.sub(r'\s+', ' ', m.group(2)).strip()
        meaning = re.sub(r'^(n|v|adj|adv|idiom|exp|phr|prep)\.\s*', '', meaning, flags=re.I)
        meaning = re.sub(r'^re:\s*', 'about ', meaning)
        key = phrase.lower()
        if not phrase or key in seen or len(meaning) < 2:
            continue
        seen.add(key)
        vocab.append((phrase, meaning))
    return vocab


def read_pdf(path):
    main, gloss = split_columns(path)
    paras = merge_short(paragraphs_from(clean_lines(main)))
    paras = [p for p in paras if not re.fullmatch(
        r'(effortless english|effortless english club|all sound.*|publish date.*|\W*)', p.strip(), re.I)]
    return paras, parse_glosses(clean_lines(gloss))


def drop_title(paras, title):
    t = re.sub(r'[^a-z]', '', title.lower())
    while paras:
        p = re.sub(r'[^a-z]', '', paras[0].lower())
        if len(paras[0]) < 70 and (not p or t[:8] in p or p in t or
                                   re.search(r'(text|lesson|conversation|story|vocabulary|pov|guide)$', p)):
            paras = paras[1:]
            continue
        break
    return paras


def strip_speaker(p):
    """'Joe: Hey...' -> 'Hey...' so read-along scoring ignores the names."""
    return re.sub(r"(^|(?<=[.!?\u2026\u201d\"]) )[A-Z][a-zA-Z]{1,14}: ", r'\1', p).strip()


# ---------------------------------------------------------- mini-story Q&A

SENT = re.compile(r'(?<=[.!?])["”’]?\s+(?=["“‘A-Z0-9])')


def sentences(text):
    return [s.strip() for s in SENT.split(text) if s.strip()]


def words(s):
    return re.findall(r"[a-z0-9']+", s.lower().replace('’', "'"))


def story_body(paras):
    """Drops the teacher's welcome before the story starts."""
    for i, p in enumerate(paras[:8]):
        if re.fullmatch(r'[*\s.]+', p) or '*****' in p.replace(' ', ''):
            return paras[i + 1:]
    for i, p in enumerate(paras[:4]):
        if re.search(r"let.s (start|begin|get started)|here we go|let.s go", p, re.I):
            tail = re.split(r"let.s (?:start|begin|get started)[^.!?]*[.!?]|here we go[.!?]|let.s go[.!?]",
                            p, flags=re.I)[-1].strip()
            return ([tail] if tail else []) + paras[i + 1:]
    return paras


def keywords_for(question, answer):
    a = words(answer)
    q = set(words(question))
    yn = a[:1] and a[0] in ('yes', 'no', 'yeah', 'nope')
    content = [w for w in a if w not in STOP and w not in q and len(w) > 2]
    if not content:
        content = [w for w in a if w not in STOP and len(w) > 2]
    group = []
    if yn:
        group += ['yes', 'yeah', 'yep', 'sure', 'of course'] if a[0] in ('yes', 'yeah') else ['no', 'not', 'nope', "didn't", "wasn't"]
    for w in content:
        if w not in group:
            group.append(w)
        if len(group) >= 8:
            break
    return [group] if group else []


def mini_items(paras):
    sents = [s for p in story_body(paras) for s in sentences(p)]
    items = []
    i = 0
    while i < len(sents):
        s = sents[i]
        if s.endswith('?') or s.endswith('?"') or s.endswith('?”'):
            ans = []
            j = i + 1
            while j < len(sents) and not sents[j].rstrip('"”').endswith('?') and len(ans) < 3:
                ans.append(sents[j])
                j += 1
            answer = ' '.join(ans)
            if answer:
                items.append({'type': 'question', 'text': s, 'answer': answer,
                              'keywords': keywords_for(s, answer)})
            i = j
        else:
            items.append({'type': 'statement', 'text': s})
            i += 1
    return items


# -------------------------------------------------------------------- main

def main():
    src, filelist, durations_path, out_path = sys.argv[1:5]
    asr = asr_merge.load(sys.argv[5] if len(sys.argv) > 5 else None)
    try:
        durations = json.load(open(durations_path))
    except FileNotFoundError:
        durations = {}
    files = []
    for ln in open(filelist, encoding='utf-8'):
        meta, path = ln.rstrip('\n').split('\t', 1)
        _, typ, sha, size = meta.split()
        if typ != 'blob' or any(p in path for p in SKIP_PARTS):
            continue
        files.append((path, sha, int(size)))

    sha_units = defaultdict(set)
    units = OrderedDict()
    for path, sha, size in files:
        parts = path.split('/')
        course_dir = parts[0]
        course = next((c for c in COURSES if c[0] == course_dir), None)
        if not course:
            continue
        depth = 3 if course[1] == 'power' else 2
        unit_dir = parts[depth - 1] if len(parts) > depth else None
        name = parts[-1]
        ext = name.rsplit('.', 1)[-1].lower()
        if ext not in ('mp3', 'pdf'):
            continue
        if unit_dir is None:
            # Loose files at course level: only the course guide is kept.
            if 'guide' not in name.lower():
                continue
            unit_dir = '0 Course guide'
        key = (course[1], unit_dir)
        units.setdefault(key, {'course': course[1], 'dir': unit_dir, 'mp3': [], 'pdf': []})
        units[key][ext].append((path, sha, size))
        if ext == 'mp3':
            sha_units[sha].add(key)

    # Flow English commentaries come in their own folder; attach them to their story.
    comm_key = ('flow', 'Flow English Commentaries')
    if comm_key in units:
        for path, sha, size in units.pop(comm_key)['mp3']:
            tag = re.search(r'\((.+)\)', path)
            tag = tag.group(1).lower() if tag else ''
            for k, u in units.items():
                if k[0] == 'flow' and tag and tag.split()[0] in u['dir'].lower():
                    u['mp3'].append((path, sha, size))
                    break

    out_courses = []
    stats = defaultdict(int)
    for cdir, cid, ctitle, cdesc in COURSES:
        keys = sorted([k for k in units if k[0] == cid], key=lambda k: order_key(k[1]))
        cunits = []
        for key in keys:
            u = units[key]
            title = 'Hướng dẫn khóa học' if u['dir'] == '0 Course guide' else pretty(u['dir'])
            uid = f'aj-{cid}-{slug(title)}'
            # Texts by kind/part.
            texts = defaultdict(list)
            for path, sha, size in sorted(u['pdf']):
                name = path.split('/')[-1]
                paras, gloss = read_pdf(f'{src}/{path}')
                texts[(kind_of(name), part_of(name))].append((name, paras, gloss))
            tracks, extra = [], []
            title_words = set(words(title)) - STOP
            for path, sha, size in sorted(u['mp3'], key=lambda t: (KIND_ORDER[kind_of(t[0].split('/')[-1])], t[0])):
                name = path.split('/')[-1]
                others = sha_units[sha] - {key}
                if others and cid == 'power' and not (title_words & set(words(name))):
                    stats['dropped_mismatched_audio'] += 1
                    continue
                k, part = kind_of(name), part_of(name)
                tx = texts.get((k, part)) or (texts.get((k, '')) if part else None)
                if not tx and k == 'ms' and not part:
                    tx = [t for (kk, _), v in texts.items() if kk == 'ms' for t in v]
                if not tx and k == 'main' and u['course'] in ('flow', 'business', 'original') and len(texts) == 1:
                    tx = next(iter(texts.values()))
                paras = []
                if tx:
                    for _, p, _ in tx:
                        paras += drop_title(p, title)
                secs = durations.get(path)
                tid = f'{uid}:{slug(name.rsplit(".", 1)[0])}'
                cues, machine = [], False
                rec = asr.get(tid)
                if rec:
                    if paras:
                        cues = asr_merge.align([x for p in paras for x in sentences(p)], rec['words'],
                                               round(secs * 1000) if secs else None)
                        stats['cues_aligned'] += len(cues)
                        stats['sentences_pdf'] += sum(len(sentences(p)) for p in paras)
                        if not cues:
                            # The PDF beside this recording is another text
                            # (the article beside its commentary): keep it
                            # to read, and use what is actually said.
                            stats['pdf_not_spoken'] += 1
                            extra.append((k, part, paras))
                            paras = []
                    if not paras:
                        sents = asr_merge.asr_sentences(rec['words'])
                        paras = asr_merge.asr_paragraphs(sents)
                        cues = [list(c) for c in sents]
                        machine = bool(paras)
                        stats['tracks_machine_text'] += machine
                else:
                    stats['tracks_without_asr'] += 1
                nwords = sum(len(words(p)) for p in paras)
                label = KIND_VI[k] + (f' {part}' if part else '')
                tr = {
                    'id': tid,
                    'kind': k, 'title': label, 'url': RAW + quote(path),
                    'bytes': size, 'seconds': round(secs) if secs else None,
                    'words': nwords, 'text': paras,
                }
                if cues:
                    tr['cues'] = cues
                if machine:
                    tr['asr'] = True
                tracks.append(tr)
                stats['tracks'] += 1
                if paras:
                    stats['tracks_with_text'] += 1
            for k, part, paras in extra:
                label = KIND_VI[k] + (f' {part}' if part else '') + ' · bài đọc'
                tracks.append({'id': f'{uid}:text-{k}{part.lower()}', 'kind': k, 'title': label,
                               'url': None, 'bytes': 0, 'seconds': None,
                               'words': sum(len(words(p)) for p in paras), 'text': paras})
            # Text-only kinds (no matching audio) are still useful to read.
            have = {(t['kind'], t['title']) for t in tracks}
            for (k, part), tx in texts.items():
                label = KIND_VI[k] + (f' {part}' if part else '')
                if (k, label) in have or any(t['kind'] == k and t['text'] for t in tracks):
                    continue
                paras = [x for _, p, _ in tx for x in drop_title(p, title)]
                if paras:
                    tracks.append({'id': f'{uid}:text-{k}{part.lower()}', 'kind': k, 'title': label,
                                   'url': None, 'bytes': 0, 'seconds': None,
                                   'words': sum(len(words(p)) for p in paras), 'text': paras})
            if not tracks:
                continue
            tracks.sort(key=lambda t: (KIND_ORDER[t['kind']], t['title']))
            def pick(kind):
                # Written text first; what the machine heard only when there is none.
                return ([t for t in tracks if t['kind'] == kind and t['text'] and not t.get('asr')]
                        or [t for t in tracks if t['kind'] == kind and t['text']])
            main_t = next(iter(pick('main')), None)
            ms_paras = [p for t in pick('ms') for p in t['text']]
            pov_t = next(iter(pick('pov')), None)
            glosses = []
            for tx in texts.values():
                for _, _, g in tx:
                    glosses += g
            main_text = ' '.join(main_t['text']) if main_t else ''
            vocab, seen = [], set()
            for phrase, meaning in glosses:
                if phrase.lower() in seen:
                    continue
                seen.add(phrase.lower())
                ex = next((s for s in sentences(main_text) if phrase.lower() in s.lower()), '')
                vocab.append({'phrase': phrase, 'meaning': meaning, 'example': ex})
            mini = mini_items(ms_paras) if ms_paras else []
            stats['units'] += 1
            stats['vocab'] += len(vocab)
            stats['questions'] += sum(1 for m in mini if m['type'] == 'question')
            cunits.append({
                'id': uid, 'title': title, 'tracks': tracks,
                'lesson': {
                    'id': uid, 'title': title, 'titleVi': ctitle, 'level': 2, 'summaryVi': '',
                    'paragraphs': [strip_speaker(x) for x in main_t['text']] if main_t else [],
                    'vocab': vocab, 'miniStory': mini,
                    'pov': {'title': 'POV', 'tense': '', 'paragraphs': pov_t['text'] if pov_t else []},
                    'speakPrompts': [],
                },
            })
        out_courses.append({'id': cid, 'title': ctitle, 'summaryVi': cdesc, 'units': cunits})

    with open(out_path, 'w', encoding='utf-8') as f:
        json.dump({'source': 'github.com/khaitq28/English-AJ-Hoge', 'courses': out_courses},
                  f, ensure_ascii=False, separators=(',', ':'))
    print(json.dumps(stats, indent=1))
    for c in out_courses:
        print(c['id'], len(c['units']))


if __name__ == '__main__':
    main()
