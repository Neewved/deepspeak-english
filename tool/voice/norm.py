"""Python copy of normalizeWords in lib/logic/text_tools.dart."""
import re

_ONES = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten',
         'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen',
         'eighteen', 'nineteen']
_TENS = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety']
_WHOLE = {"won't": 'will not', "can't": 'can not', 'cannot': 'can not', "shan't": 'shall not',
          "i'm": 'i am', "let's": 'let us', "it's": 'it is', "he's": 'he is', "she's": 'she is',
          "that's": 'that is', "what's": 'what is', "there's": 'there is', "here's": 'here is',
          "who's": 'who is', "where's": 'where is', 'gonna': 'going to', 'wanna': 'want to',
          'okay': 'ok', 'grandma': 'grandma', 'mum': 'mom'}
_TAILS = {'re': 'are', 'll': 'will', 've': 'have', 'd': 'would', 'm': 'am'}


def number_to_words(n):
    if n < 0 or n > 9999:
        return str(n)
    if n < 20:
        return _ONES[n]
    if n < 100:
        t = _TENS[n // 10]
        return t if n % 10 == 0 else f'{t} {_ONES[n % 10]}'
    if n < 1000:
        rest = n % 100
        head = f'{_ONES[n // 100]} hundred'
        return head if rest == 0 else f'{head} {number_to_words(rest)}'
    rest = n % 1000
    head = f'{number_to_words(n // 1000)} thousand'
    return head if rest == 0 else f'{head} {number_to_words(rest)}'


def normalize_words(text):
    s = text.lower()
    s = re.sub('[‘’ʼ`]', "'", s)
    s = re.sub('[“”]', '"', s)
    s = re.sub(r'[-–—/]', ' ', s)
    out = []
    for raw in s.split():
        w = re.sub(r"[^a-z0-9'%]", '', raw)
        w = re.sub(r"^'+|'+$", '', w)
        if not w:
            continue
        if re.fullmatch(r'\d+%', w):
            out += normalize_words(f'{number_to_words(int(w[:-1]))} percent')
            continue
        if re.fullmatch(r'\d+', w):
            out += number_to_words(int(w)).split(' ')
            continue
        if w in _WHOLE:
            out += _WHOLE[w].split(' ')
            continue
        if w.endswith("n't"):
            out += [w[:-3], 'not']
            continue
        m = re.fullmatch(r"(.+)'(re|ll|ve|d|m)", w)
        if m:
            out += [m.group(1).replace("'", ''), _TAILS[m.group(2)]]
            continue
        w = w.replace("'", '')
        if w:
            out.append(w)
    return out
