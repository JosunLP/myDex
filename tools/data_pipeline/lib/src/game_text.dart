/// Japanese reading aid: base length, reading length, base, reading – followed
/// by the base again. Sometimes introduced by a stray "！".
final _furigana = RegExp('！?([\u0001-\u0008])([\u0001-\u001f])');

/// Line break after a soft hyphen: the word continues.
final _softBreak = RegExp('\u00ad\\s*');

/// Hyphen before a line break (older sources: before a space).
final _hyphenBreak = RegExp(r'(\p{L}+|\p{N}+)- (\p{L}+|\p{N}+)', unicode: true);

final _digit = RegExp(r'\p{N}', unicode: true);

/// Sentence end without a space: the source lost the line break.
final _gluedSentence = RegExp(
  r'(\p{Ll}{2}[.!?])(?=\p{Lu}\p{Ll})',
  unicode: true,
);

/// Lost space inside a sentence ("seinemRücken"), except in names of the
/// games such as "PokéNav".
final _gluedWord = RegExp(
  r'(?<!Pok[eé]|Anti)(?<=\p{Ll}\p{Ll})(?=\p{Lu}\p{Ll}\p{Ll})',
  unicode: true,
);
final _word = RegExp(r"[\p{L}'’]+(?:-[\p{L}'’]+)*", unicode: true);

/// After these a hyphen stands for an omitted part ("Feuer- und Eis-Attacken").
const _suspended = {
  'de': {'und', 'u', 'oder', 'bis', 'sowie', 'als', 'noch', 'statt', 'bzw'},
  'en': {'and', 'or', 'to', 'nor'},
  'fr': {'et', 'ou', 'ni'},
  'es': {'y', 'o', 'u', 'e', 'ni'},
  'it': {'e', 'ed', 'o', 'od', 'né'},
};

final _whitespace = RegExp('[ \t\n\r\f\u00a0]+');

/// Words of a text in lower case, for [cleanGameText]. Parts around a
/// hyphen break do not count: "ver- strömt" is neither "ver" nor "strömt".
Iterable<String> wordsOf(String text) => _word
    .allMatches(
      text
          .replaceAll(_softBreak, '')
          .replaceAll(_whitespace, ' ')
          .replaceAll(_hyphenBreak, ' '),
    )
    .map((m) => m.group(0)!.toLowerCase());

/// In-game text as running text: the games' line and page breaks, soft
/// hyphens and control characters are layout, not content.
///
/// [words] is the vocabulary of the language ([wordsOf] all texts). It tells
/// a hyphenated line break ("ver-\nströmt") from a hyphen that belongs to the
/// word ("peut-\nêtre").
String cleanGameText(
  String text,
  String language, {
  Set<String> words = const {},
}) {
  var s = text.replaceAll(r'\n', '\n');
  if (language.startsWith('ja')) {
    for (
      var m = _furigana.firstMatch(s);
      m != null;
      m = _furigana.firstMatch(s)
    ) {
      final skip = m.group(1)!.codeUnitAt(0) + m.group(2)!.codeUnitAt(0);
      final end = m.end + skip;
      s = s.substring(0, m.start) + (end < s.length ? s.substring(end) : '');
    }
  }
  s = s.replaceAll(_softBreak, '');
  // Chinese has no spaces between words, Japanese game texts use wide ones.
  final space = switch (language) {
    'zh-Hans' || 'zh-Hant' => '',
    'ja' || 'ja-Hrkt' => '\u3000',
    _ => ' ',
  };
  if (space == ' ') {
    return s
        .replaceAll(_whitespace, ' ')
        .replaceAllMapped(_hyphenBreak, (m) {
          final before = m.group(1)!, after = m.group(2)!;
          if (_suspended[language]?.contains(after.toLowerCase()) ?? false) {
            return m.group(0)!;
          }
          if (words.contains('$before$after'.toLowerCase())) {
            return '$before$after';
          }
          final capital = after[0] != after[0].toLowerCase();
          return capital ||
                  _digit.hasMatch('$before$after') ||
                  language == 'en' ||
                  // Always hyphenated in French ("demi-journée").
                  (language == 'fr' && before.toLowerCase() == 'demi') ||
                  words.contains('$before-$after'.toLowerCase())
              ? '$before-$after'
              : '$before$after';
        })
        .replaceAllMapped(_gluedSentence, (m) => '${m.group(1)} ')
        .replaceAll(_gluedWord, ' ')
        .trim();
  }
  return s
      .replaceAll(RegExp('[\u3000 ]*[\n\r\f]+[\u3000 ]*'), space)
      .replaceAll(RegExp('[\u0000-\u001f]'), '')
      .replaceAll(RegExp('\u3000+'), '\u3000')
      .trim();
}

/// Dashes, "N/A" and texts with an unfilled variable are no descriptions.
bool isEmptyGameText(String text) =>
    text.contains('[VAR') ||
    text == 'N/A' ||
    RegExp(r'^[\s\-–—―ー－?？.…]*$').hasMatch(text);

/// Texts that stand for "no description" in the games' files ("Dummy Data",
/// "This move can't be used …"): the same text for at least [threshold]
/// different entities. Real descriptions are shared by a handful at most.
Set<String> placeholderTexts(
  Iterable<(int, String)> texts, {
  int threshold = 12,
}) {
  final refs = <String, Set<int>>{};
  for (final (ref, text) in texts) {
    refs.putIfAbsent(text, () => {}).add(ref);
  }
  return {
    for (final e in refs.entries)
      if (e.value.length >= threshold) e.key,
  };
}
