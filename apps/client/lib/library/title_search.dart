/// Search folding v1 only: never use this value as an identity or display title.
/// Latin accent variants, common ligatures, typography and full-width ASCII.
String foldTitleForSearch(String text) {
  final output = StringBuffer();
  var latinBase = false;
  for (var rune in text.toLowerCase().runes) {
    if (rune >= 0xff01 && rune <= 0xff5e) rune -= 0xfee0;
    if (rune >= 0x0300 && rune <= 0x036f && latinBase) continue;
    final character = String.fromCharCode(rune).toLowerCase();
    final folded = _latinFold[character] ?? _typography[character] ?? character;
    output.write(folded);
    latinBase = folded.codeUnits.every((c) => c >= 97 && c <= 122);
  }
  return output.toString().replaceAll(_spaces, ' ').trim();
}

final _spaces = RegExp(r'[\s\u2000-\u200b\u202f\u205f\u3000]+');
const _typography = {
  '’': "'",
  '‘': "'",
  'ʼ': "'",
  '‐': '-',
  '‑': '-',
  '‒': '-',
  '–': '-',
  '—': '-',
  '−': '-',
};
final _latinFold = <String, String>{
  for (final group in const {
    'àáâãäåāăąǎǟǡǻȁȃạảấầẩẫậắằẳẵặ': 'a',
    'çćĉċč': 'c',
    'ďđð': 'd',
    'èéêëēĕėęěȅȇẹẻẽếềểễệ': 'e',
    'ĝğġģ': 'g',
    'ĥħ': 'h',
    'ìíîïĩīĭįıǐȉȋịỉ': 'i',
    'ĵ': 'j',
    'ķ': 'k',
    'ĺļľŀł': 'l',
    'ñńņňŋ': 'n',
    'òóôõöøōŏőǒǿȍȏơọỏốồổỗộớờởỡợ': 'o',
    'ŕŗř': 'r',
    'śŝşšș': 's',
    'ţťŧț': 't',
    'ùúûüũūŭůűųǔȕȗưụủứừửữự': 'u',
    'ŵ': 'w',
    'ýÿŷỳỵỷỹ': 'y',
    'źżž': 'z',
    'æǽ': 'ae',
    'œ': 'oe',
    'ß': 'ss',
    'þ': 'th',
  }.entries)
    for (final rune in group.key.runes) String.fromCharCode(rune): group.value,
};
