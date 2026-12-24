"""Audits the житија in assets/data/saints.json and writes
docs/review/lives-audit.md (issue #16).

    python tool/audit_lives.py

Reads only the built dataset, never changes it. The report lists

  * every life under 200 characters, with its source and text;
  * the automated text problems, counted by category with examples;
  * "За преглед": what a person has to look at (wrong-looking facts, names
    and wording are never changed by a script).

The categories marked "fixed by the build" are the ones tool/build_saints.py
puts right (normalize_text); the Dart test test/saints_dataset_test.dart
asserts they stay at zero. The rest are only reported.
"""

import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / 'assets' / 'data' / 'saints.json'
REPORT = ROOT / 'docs' / 'review' / 'lives-audit.md'

SHORT = 200
CYR = 'А-Яа-яЀ-ӿ'
LOWER = 'а-шѓќјљњџѕѐѝ'
EXAMPLES = 12

ENTITY = re.compile(r'&(#\d+|#x[0-9a-fA-F]+|[a-zA-Z]+);')
TAG = re.compile(r'</?[a-zA-Z][^>]*>')
ODD = re.compile('[     ​‌‍⁠'
                 '﻿­]')
# The same rules as tool/build_saints.py, so "fixed" means "audit finds none".
NO_SPACE_AFTER = re.compile(r'[%s]{2}[.,;:!?][%s]' % (CYR, CYR))
SPACE_BEFORE = re.compile(r'[%s\d)“”„"] +[.,;:!?](?=\s|$|[%s])' % (CYR, CYR))
DOUBLED = re.compile(r'(?<=[%s])\.\.(?!\.)|,,+|;;+|::+' % CYR)
LOOSE_SPACE = re.compile(r'[ \t]{2,}|[ \t]+\n|\n[ \t]+|^\s|\s$')
# Not fixed: a mark glued to a word after a single letter is usually a
# one-letter abbreviation (т.е., т.н.).
NO_SPACE_ABBREV = re.compile(r'(?<![%s])[%s][.,;:!?][%s]' % (CYR, CYR, CYR))
REPEATED = re.compile(r'(?<![%s])([%s]{2,}) \1(?![%s])' % (CYR, CYR, CYR),
                      re.I)
MIXED_SCRIPT = re.compile(r'(?=\w*[%s])(?=\w*[A-Za-z])\w+' % CYR)
FOOTNOTE = re.compile(r'(?<=[%s])\d+(?=[\s.,;:)]|$)|\[\d+\]|\^\d+|[¹²³⁴⁵⁶⁷⁸⁹]'
                      % CYR)
LOWER_AFTER_STOP = re.compile(r'([%s]+|\d+)([.!?]) ([%s])' % (CYR, LOWER))
QUESTION_MARK_IN_WORD = re.compile(r'\?\?|[%s]\?[%s]' % (CYR, CYR))
KNOWN_TYPOS = re.compile(r'епсикоп|чудотовор|Чудотовор|Рождесво|Хритос|'
                         r'Богородца|мачнеик', re.I)
ABBREVIATIONS = {'год', 'гл', 'ст', 'бр', 'пр', 'сл', 'св', 'итн', 'проф',
                 'арх', 'игум', 'стар'}
FINAL = '.!?…“”"»)'


def texts(data):
    for s in data['saints']:
        if s.get('life'):
            yield s['id'], s['name'], s.get('life_source', '?'), s['life'], s
    for f in data['feasts']:
        if f.get('life'):
            yield f['id'], f['name'], 'feast', f['life'], f


def first(rx, text):
    m = rx.search(text)
    return m


def excerpt(text, m, pad=30):
    a, b = max(0, m.start() - pad), min(len(text), m.end() + pad)
    return ('…' if a else '') + text[a:b].replace('\n', '⏎') + \
        ('…' if b < len(text) else '')


def unbalanced(text):
    out = []
    if text.count('„') != text.count('“') + text.count('”'):
        out.append('„ “')
    if text.count('(') != text.count(')'):
        out.append('( )')
    if text.count('«') != text.count('»'):
        out.append('« »')
    return out


def lowercase_after_stop(text):
    for m in LOWER_AFTER_STOP.finditer(text):
        word = m.group(1)
        if word.isdigit() or len(word) <= 3 or word.lower() in ABBREVIATIONS:
            continue
        return m
    return None


def troparion_repeated(rec):
    """The troparion (or kontakion) shows up again before the hymns."""
    life = rec['life']
    start = life.find('\n\nТропар\n')
    body = life if start < 0 else life[:start]
    for key in ('troparion', 'kontakion'):
        hymn = rec.get(key)
        if hymn and len(hymn) > 40:
            if hymn[:60] in body or life.count(hymn[:60]) > 1:
                return key
    return None


def looks_like_cross_reference(life):
    return len(life) < SHORT and re.search(
        r'(?:^|\s)(?:Види|види|За неговото житие|За нивните житија|'
        r'прочитајте)', life) is not None


def main():
    data = json.loads(DATA.read_text(encoding='utf-8'))
    recs = list(texts(data))
    short = sorted((len(t), i, n, src, t) for i, n, src, t, _ in recs
                   if len(t) < SHORT)

    # category -> [(id, name, excerpt)], fixed by the build or only reported
    cats = [
        ('fixed', 'HTML ентитети (&amp; …) или ознаки (<b> …)',
         lambda t, r: first(ENTITY, t) or first(TAG, t)),
        ('fixed', 'Неделива празнина или знак со нулта ширина',
         lambda t, r: first(ODD, t)),
        ('fixed', 'Двојни празнини, празнина на крај на ред или на рабовите',
         lambda t, r: first(LOOSE_SPACE, t)),
        ('fixed', 'Нема празнина по знак (.,;:!?) пред буква',
         lambda t, r: first(NO_SPACE_AFTER, t)),
        ('fixed', 'Празнина пред интерпункциски знак',
         lambda t, r: first(SPACE_BEFORE, t)),
        ('fixed', 'Удвоен знак (,, ;; :: или „..“ по буква)',
         lambda t, r: first(DOUBLED, t)),
        ('kept', 'Нема празнина по знак по една буква (т.е., т.н. – кратенки, '
                 'се оставаат)',
         lambda t, r: first(NO_SPACE_ABBREV, t)),
        ('report', 'Збор повторен два пати по ред („и и“)',
         lambda t, r: first(REPEATED, t)),
        ('report', 'Латински букви измешани во кирилски збор',
         lambda t, r: first(MIXED_SCRIPT, t)),
        ('report', 'Знак „?“ внатре во збор (изгубена буква од cp1251)',
         lambda t, r: first(QUESTION_MARK_IN_WORD, t)),
        ('report', 'Нурнат број или белешка залепена за збор',
         lambda t, r: first(FOOTNOTE, t)),
        ('report', 'Реченица со мала буква по точка (освен кратенки)',
         lambda t, r: lowercase_after_stop(t)),
        ('report', 'Познати печатни грешки (епсикоп, чудотовор …)',
         lambda t, r: first(KNOWN_TYPOS, t)),
    ]
    results = []
    for kind, label, fn in cats:
        hits = []
        for i, n, src, t, rec in recs:
            m = fn(t, rec)
            if m:
                hits.append((i, n, src, excerpt(t, m)))
        results.append((kind, label, hits))

    # categories that do not return a regex match
    extra = []
    hits = [(i, n, src, ', '.join(unbalanced(t)))
            for i, n, src, t, _ in recs if unbalanced(t)]
    extra.append(('report', 'Небалансирани „ “ / ( ) / « »', hits))
    hits = [(i, n, src, '…' + t[-50:].replace('\n', '⏎'))
            for i, n, src, t, _ in recs if t.rstrip()[-1] not in FINAL]
    extra.append(('report', 'Житие што завршува без крајна интерпункција '
                            '(скратено?)', hits))
    hits = [(i, n, src, rec.get('troparion', '')[:50] + '…')
            for i, n, src, t, rec in recs if troparion_repeated(rec)]
    extra.append(('report', 'Тропарот (или кондакот) е повторен во житието',
                  hits))
    results += extra

    sources = Counter(src for _, _, src, _, _ in recs)
    L = [
        '# Ревизија на житијата',
        '',
        'Автоматски создадено од `tool/audit_lives.py` (`python '
        'tool/audit_lives.py`) од `assets/data/saints.json`. Не го менувајте '
        'рачно. Се однесува на issue #16.',
        '',
        '## Бројки',
        '',
        '- Житија (светители и празници): %d (%s)' % (
            len(recs), ', '.join('%s %d' % kv for kv in sorted(
                sources.items()))),
        '- Пократки од 200 знаци: %d' % len(short),
        '- Пократки од 400 знаци: %d' % sum(
            1 for _, _, _, t, _ in recs if len(t) < 400),
        '',
        '## Автоматски проблеми во текстот',
        '',
        '„Поправа сградбата“ значи дека `tool/build_saints.py` ги средува '
        'при секое градење и дека тестот во `test/saints_dataset_test.dart` '
        'бара нула. Другите само се пријавуваат.',
        '',
        '| Категорија | Што прави | Житија |',
        '|---|---|---|',
    ]
    names = {'fixed': 'поправа сградбата', 'kept': 'се оставa',
             'report': 'само се пријавува'}
    for kind, label, hits in results:
        L.append('| %s | %s | %d |' % (label, names[kind], len(hits)))
    for kind, label, hits in results:
        L += ['', '### %s (%d)' % (label, len(hits)), '']
        if not hits:
            L.append('Нема.')
            continue
        for i, n, src, ex in hits[:EXAMPLES]:
            L.append('- `%s` (%s, %s): `%s`' % (i, n, src, ex))
        if len(hits) > EXAMPLES:
            L.append('- … и уште %d' % (len(hits) - EXAMPLES))

    L += ['', '## Житија пократки од 200 знаци (%d)' % len(short), '',
          'Извор `mpc` е текстот на МПЦ (mpc.org.mk); `catalog` е каталогот. '
          'Проверка на сајтот на МПЦ (еден страница по ден, со '
          'опишан User-Agent): за сите 46 житија од МПЦ, прочитаната страница '
          'е еднаква на зачуваниот текст – скратеноста е во самиот извор, не '
          'во читачот. Единствен „пример“ е „Свети Ангел Лерински“, каде што '
          'МПЦ самата печати „...“; тоа не е житие и градењето го '
          'отфрла.', '',
          'Каталожните записи од еден ред најчесто само упатуваат на друг '
          'ден („Види 6 мај“); тоа не е житие и треба да се прикаже како '
          'кратка забелешка (issue #16, точка 4).', '']
    for length, i, n, src, t in short:
        L.append('- **%s** `%s` — %s, %d знаци%s' % (
            n, i, src, length,
            ', упатување' if looks_like_cross_reference(t) else ''))
        L.append('  > ' + t.replace('\n', ' ⏎ '))

    L += review_section(recs, data)
    REPORT.write_text('\n'.join(L) + '\n', encoding='utf-8')
    print('wrote', REPORT.relative_to(ROOT))
    print('short lives:', len(short))
    for kind, label, hits in results:
        print('%-7s %4d  %s' % (kind, len(hits), label))


def review_section(recs, data):
    """What a person should look at. Never changed by any script."""
    L = ['', '## За преглед', '',
         'Ова се сомнителни места што скрипта не смее да ги менува (факти, '
         'имиња, правопис, богословски изрази). Секое е причина за преглед, '
         'не потврдена грешка.', '']
    items = []
    for i, n, src, t, rec in recs:
        for m in re.finditer(r'\?\?', t):
            items.append((i, n, 'Загубени букви („??“ наместо знаци, '
                          'веројатно „Го“ во „Господинец“): ' + excerpt(t, m)))
        for m in KNOWN_TYPOS.finditer(t):
            items.append((i, n, 'Печатна грешка „%s“: %s' % (
                m.group(), excerpt(t, m))))
        m = FOOTNOTE.search(t)
        if m and re.search(r'[%s]\d' % CYR, t):
            items.append((i, n, 'Број залепен за збор (белешка од изворот?): '
                          + excerpt(t, m)))
        m = REPEATED.search(t)
        if m:
            items.append((i, n, 'Повторен збор „%s“ (можеби намерно): %s' % (
                m.group(), excerpt(t, m))))
    for s in data['saints']:
        name = s['name']
        if re.match(r'Свети [А-Я][а-я]*(?:ија|ица|ина|ка)\b(?!,)', name) \
                and not re.match(r'Свети (?:Илија|Јован|Исаија|Ананија|Јеремија|Захарија|Авија|Мартинијан)', name):
            items.append((s['id'], name, 'Машки наслов пред женско име '
                          '(„Свети“ + име на „-а/-ија“) – род или име?'))
    for length, i, n, src, t in ((len(t), i, n, src, t)
                                 for i, n, src, t, _ in recs
                                 if len(t) < SHORT):
        if src == 'mpc' and length < 60:
            items.append((i, n, 'Многу кратко житие од МПЦ (%d знаци): '
                          'вистинската содржина може да постои на друго '
                          'место (Пролог).' % length))
    for i, n, src, t, _ in recs:
        if src == 'catalog' and t.rstrip()[-1] not in FINAL:
            items.append((i, n, 'Каталожен текст без крајна интерпункција: …'
                          + t[-40:].replace('\n', '⏎')))
    if not items:
        L.append('Ништо.')
        return L
    L.append('Вкупно %d забелешки.' % len(items))
    L.append('')
    for i, n, why in sorted(items):
        L.append('- `%s` (%s): %s' % (i, n, why))
    return L


if __name__ == '__main__':
    main()
