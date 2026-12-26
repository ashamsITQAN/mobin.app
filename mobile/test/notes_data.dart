// The reader's notes the tests begin with, as the web app keeps them (the same that its own window was pictured with).
import 'dart:convert';

final written = DateTime.utc(2026, 12, 17, 9).millisecondsSinceEpoch, changed = DateTime.utc(2026, 12, 18, 6).millisecondsSinceEpoch;

final someNotes = <String, Map<String, Object>>{
  'ayah:2:7': {
    't': 'الختم على القلب عقوبة على الإعراض بعد البيان.\nاللهم لا تجعلنا منهم.',
    'title': 'تدبر في الختم',
    'tags': ['تدبر', 'القلب'],
    'col': '#3fae5a',
    'page': 3,
    'surah': 2,
    'u': changed,
    'c': written,
  },
  'word:2:8:3': {'t': 'كلمة «يقول» هنا قول باللسان فقط.', 'page': 3, 'surah': 2, 'text': 'يَقُولُ', 'u': written, 'c': written},
  'ayah:2:12': {'t': 'تعليق بلا لون ولا وسم.', 'page': 3, 'surah': 2, 'u': written, 'c': written},
  'ayah:2:14': {
    't': 'تعليق بوسم ملوّن.',
    'tags': ['القلب'],
    'page': 3,
    'surah': 2,
    'u': written,
    'c': written,
  },
  'page:3': {'t': 'تعليق على الصفحة.', 'page': 3, 'surah': 2, 'u': written, 'c': written},
  'surah:2': {'t': 'تعليق على السورة.', 'page': 2, 'surah': 2, 'u': written, 'c': written},
  'page:2': {'t': 'تعليق على الصفحة الثانية.', 'col': '#3b8fe0', 'page': 2, 'surah': 2, 'u': written, 'c': written},
};

/// What the phone holds when the reader has those notes, a colour for the tag «القلب» and a name.
Map<String, Object> withNotes([Map<String, Object> more = const {}]) => {
  'iqra-wmark': '',
  'iqra-notes': jsonEncode(someNotes),
  'iqra-activity': jsonEncode({
    's': <String, Object>{},
    'kh': {'n': 0, 'done': <Object>[], 'last': -1, 't': 0},
    'tagc': {'القلب': '#e0569b'},
    'tgt': 1,
  }),
  'iqra-author': 'أحمد',
  ...more,
};
