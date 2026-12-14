"""Builds assets/dict.json, the English-Vietnamese dictionary for tapped words.

    python -I tool/build_dictionary.py <EVDatabase.db> tool/mt_sentences.json assets/dict.json

The source is Hồ Ngọc Đức's free English-Vietnamese dictionary (GPL), as the
SQLite file in github.com/meokisama/EVDictionaryGUI. Only words that occur in
the lessons are kept. Output:
  {"w": {headword: [ipa, [[pos, [meaning, ...], [[example, meaning], ...]], ...]]},
   "f": {form: headword}}
"""
import json
import re
import sqlite3
import sys
from html.parser import HTMLParser

WORD = re.compile(r"[a-z]+(?:'[a-z]+)?")


class Entry(HTMLParser):
    """Reads <h2>pos</h2><ul><li>meaning<ul><li>example:<i> nghĩa</i>..."""

    def __init__(self):
        super().__init__()
        self.ipa = ''
        self.senses = []  # [pos, means, examples]
        self.depth = 0
        self.tag = None
        self.buf = ''
        self.in_i = False
        self.ex_en = ''
        self.ex_vi = ''

    def _sense(self):
        if not self.senses:
            self.senses.append(['', [], []])
        return self.senses[-1]

    def handle_starttag(self, tag, attrs):
        if tag == 'ul':
            self._flush()
            self.depth += 1
        elif tag == 'li':
            self._flush()
            self.buf = ''
            self.ex_en = self.ex_vi = ''
        elif tag == 'i':
            self.in_i = True
        self.tag = tag

    def handle_endtag(self, tag):
        if tag == 'h3':
            self.ipa = self.buf.strip().strip('/')
            self.buf = ''
        elif tag == 'h2':
            self.senses.append([self.buf.strip(), [], []])
            self.buf = ''
        elif tag == 'h1':
            self.buf = ''
        elif tag == 'i':
            self.in_i = False
        elif tag == 'li':
            self._flush()
        elif tag == 'ul':
            self._flush()
            self.depth -= 1

    def handle_data(self, data):
        if self.in_i and self.depth >= 2:
            self.ex_vi += data
        else:
            self.buf += data

    def _flush(self):
        text = self.buf.strip()
        if self.depth == 1 and text:
            self._sense()[1].append(text)
        elif self.depth >= 2 and (text or self.ex_vi):
            en = text.rstrip(':').strip()
            if en and self.ex_vi.strip():
                self._sense()[2].append([en, self.ex_vi.strip()])
        self.buf = ''
        self.ex_vi = ''


SEE = re.compile(r'\*\s*xem\s+([a-z]+)')
OF = re.compile(r'(?:của|of)\s+([a-z]+)\)?\s*$')


def redirect(html):
    """'went' says '* xem go'; 'is' says 'ngôi 3 số ít ... của be'."""
    m = SEE.search(html)
    if m:
        return m.group(1)
    p = Entry()
    p.feed(html)
    if all(not means for _, means, _ in p.senses):
        for pos, _, _ in p.senses:
            m = OF.search(pos)
            if m:
                return m.group(1)
    return None


def parse(html):
    p = Entry()
    p.feed(html)
    out = []
    for pos, means, ex in p.senses:
        means = [m for m in means if m][:4]
        if means:
            out.append([pos, means, ex[:2]])
    return p.ipa, out[:6]


def forms(w):
    """Base forms a word may come from, most likely first."""
    out = []
    if w.endswith("'s") or w.endswith("'ll") or w.endswith("'re") or w.endswith("'ve") or w.endswith("'d"):
        out.append(w.split("'")[0])
    if w.endswith("n't"):
        out.append(w[:-3])
    for suf, rep in [('ies', 'y'), ('ied', 'y'), ('ier', 'y'), ('iest', 'y'),
                     ('ves', 'f'), ('es', ''), ('s', ''), ('ed', ''), ('ed', 'e'),
                     ('ing', ''), ('ing', 'e'), ('er', ''), ('er', 'e'), ('est', ''),
                     ('est', 'e'), ('ly', ''), ('d', '')]:
        if w.endswith(suf) and len(w) - len(suf) >= 2:
            b = w[:-len(suf)] + rep
            out.append(b)
            if len(b) > 2 and b[-1] == b[-2] and not rep:
                out.append(b[:-1])  # running -> run
    return out


def main():
    db, sents, dst = sys.argv[1:4]
    con = sqlite3.connect(db)
    rows = {}
    for word, html in con.execute('select word, html from av'):
        w = word.strip().lower()
        if w and (w not in rows or len(html) > len(rows[w])):
            rows[w] = html
    seen = set()
    for s in json.load(open(sents)):
        seen.update(WORD.findall(s.lower().replace('’', "'")))
    words, fmap = {}, {}
    def entry(h):
        if h not in words and h in rows:
            ipa, senses = parse(rows[h])
            if senses:
                words[h] = [ipa, senses]
        return h in words

    for w in sorted(seen):
        head = None
        for c in [w] + forms(w):
            if c not in rows:
                continue
            if entry(c):
                head = c
                break
            r = redirect(rows[c])
            if r and entry(r):
                head = r
                break
        if not head:
            continue
        if head != w:
            fmap[w] = head
    json.dump({'w': words, 'f': fmap}, open(dst, 'w'), ensure_ascii=False,
              separators=(',', ':'))
    print(f'{len(seen)} words in lessons, {len(words)} entries, {len(fmap)} forms')


if __name__ == '__main__':
    main()
