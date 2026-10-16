/// True when the first letter is from a right-to-left script (Arabic, Hebrew, Persian…).
bool isRtlText(String s) {
  // Latin with accents, or Hebrew through Arabic Extended-A.
  final first = RegExp(r'[A-Za-z\u00C0-\u024F\u0590-\u08FF]').firstMatch(s);
  return first != null && first[0]!.codeUnitAt(0) >= 0x0590;
}
