"""Unit tests for the text normalisation in tool/build_saints.py.

    python3 -m unittest tool/test_build_saints.py
"""

import sys
import unittest
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_saints import correct_words, has_letters, normalize_text  # noqa: E402


class NormalizeText(unittest.TestCase):
    def test_space_after_punctuation(self):
        self.assertEqual(normalize_text('рече,и дојде.Тој'), 'рече, и дојде. Тој')
        self.assertEqual(normalize_text('Св.Јован'), 'Св. Јован')

    def test_one_letter_abbreviations_stay(self):
        for t in ('т.е. тоа', 'т.н. монах', 'во 5 в.н.е. година', 'Јн.3,16'):
            self.assertEqual(normalize_text(t), t)

    def test_space_before_punctuation(self):
        self.assertEqual(normalize_text('Јона , стигна .'), 'Јона, стигна.')
        self.assertEqual(normalize_text('рече „да“ , и'), 'рече „да“, и')

    def test_doubled_punctuation(self):
        self.assertEqual(normalize_text('се упокои..'), 'се упокои.')
        self.assertEqual(normalize_text('а,, б'), 'а, б')

    def test_ellipses_and_quoted_gaps_stay(self):
        for t in ('и така...', '„..дај ја раката“', 'ако ... тогаш'):
            self.assertEqual(normalize_text(t), t)

    def test_entities_tags_and_odd_characters(self):
        self.assertEqual(normalize_text('Св.&nbsp;Лука &amp; Марко'),
                         'Св. Лука & Марко')
        self.assertEqual(normalize_text('<b>Тропар</b>​'), 'Тропар')
        self.assertEqual(normalize_text('а б'), 'а б')

    def test_whitespace_keeps_paragraphs(self):
        self.assertEqual(normalize_text('Житие. \n\nТропар\nТ.  т'),
                         'Житие.\n\nТропар\nТ. т')

    def test_counts_one_per_fix_type(self):
        counts = defaultdict(int)
        normalize_text('Јона , а,б', counts)
        self.assertEqual(dict(counts), {'space_before_punctuation': 1})

    def test_idempotent(self):
        t = normalize_text('Св.Петар , рече,, а Бог..')
        self.assertEqual(normalize_text(t), t)

    def test_placeholder_is_not_a_life(self):
        self.assertFalse(has_letters('...'))
        self.assertTrue(has_letters('Живееше во Лерин.'))


class WordCorrectionTest(unittest.TestCase):
    def test_misspellings_are_put_right(self):
        self.assertEqual(correct_words('за епсикоп, епсикопот'), 'за епископ, епископот')
        self.assertEqual(correct_words('чудотоворец и чудотоворни мошти'), 'чудотворец и чудотворни мошти')
        self.assertEqual(correct_words('Михаил-Борис2, кој'), 'Михаил-Борис, кој')

    def test_women_saints_get_света_in_names_only(self):
        self.assertEqual(correct_words('Свети Емилија (375)', True), 'Света Емилија (375)')
        self.assertEqual(correct_words('Свети Касија (Касијани)', True), 'Света Касија (Касијани)')
        self.assertEqual(correct_words('Свети Емилијан', True), 'Свети Емилијан')
        self.assertEqual(correct_words('Свети Емилија', False), 'Свети Емилија')

    def test_correct_text_is_untouched(self):
        for text in ('епископ', 'чудотворец', 'Борис', 'Свети Климент'):
            self.assertEqual(correct_words(text, True), text)


if __name__ == '__main__':
    unittest.main()
