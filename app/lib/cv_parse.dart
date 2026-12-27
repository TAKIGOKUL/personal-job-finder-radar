/// Finds application details in the text of a CV. Only what the CV says; nothing is guessed.
library;

RegExp _i(String s) => RegExp(s, caseSensitive: false);
final _head = _i(r'^(professional |career )?(summary|objective|profile|education|academics?|experience|work experience|employment|projects?|certifications?|achievements.*|(technical |key |core )?(skills|competencies).*|experience.*|languages|interests|references)\s*:?$');

/// Row names in skill tables that have no colon.
final _label = RegExp(r'^(?:(?:Programming )?Languages|AI & ML|AI/ML|Front-?end|Back-?end(?: & (?:DB|Databases?))?|Databases?|DevOps(?: & Tools)?|Tools(?: & \w+)?|Frameworks|Libraries|Cloud|Mobile|Web)\s+(?=[A-Z])');

/// Profile fields (see `profileFields`) found in [text].
Map<String, String> cvDetails(String text) {
  final lines = [for (final l in text.replaceAll('\u00a0', ' ').split(RegExp(r'[\r\n]+'))) if (l.trim().isNotEmpty) l.trim().replaceAll(RegExp(r'\s+'), ' ')];
  if (lines.isEmpty) return {};
  final all = lines.join('\n'), out = <String, String>{};
  void put(String k, String? v) {
    final s = v?.trim() ?? '';
    if (s.isNotEmpty) out.putIfAbsent(k, () => s);
  }

  put('email', RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+').firstMatch(all)?[0]);
  final phone = RegExp(r'(?<![\d.])(\+\d{1,3}[\s-]?)?(\(?\d[\d\s()-]{8,13}\d)(?![\d.])').allMatches(all).where((m) {
    final n = m[2]!.replaceAll(RegExp(r'\D'), '').length;
    return n >= 10 && n <= 12 && !RegExp(r'(19|20)\d\d\s*[-–]\s*(19|20)\d\d').hasMatch(m[0]!);
  }).firstOrNull;
  if (phone != null) put('phone', '${phone[1] == null ? '' : '${phone[1]!.replaceAll(RegExp(r'[\s-]'), '')} '}${phone[2]!.replaceAll(RegExp(r'\D'), '')}');

  String url(String s) => s.startsWith('http') ? s : 'https://$s';
  final li = _i(r'(?:https?://)?(?:www\.)?linkedin\.com/in/[\w%-]+').firstMatch(all)?[0], gh = _i(r'(?:https?://)?(?:www\.)?github\.com/[\w-]+').firstMatch(all)?[0];
  if (li != null) put('linkedin', url(li));
  if (gh != null) put('github', url(gh));

  // The contact block is everything above the first heading.
  final cut = lines.indexWhere(_head.hasMatch), top = lines.take(cut > 0 ? cut : 6).take(8).toList();
  final bits = [for (final l in top) ...l.split(RegExp(r'\s*[|•·;]\s*|\s{2,}'))];
  final site = _i(r'^(?:portfolio\s*:?\s*)?((?:https?://)?(?:www\.)?[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:dev|me|com|in|io|app|tech|net|org|xyz|site|co)(?:/\S*)?)$');
  for (final b in bits) {
    final m = site.firstMatch(b);
    if (m != null && !_i(r'linkedin\.|github\.com|@').hasMatch(b)) put('portfolio', url(m[1]!));
  }
  put('name', top.where((l) => !RegExp(r'[\d@|/:]').hasMatch(l) && l.split(' ').length <= 5 && !_i(r'resume|curriculum|^cv$').hasMatch(l)).firstOrNull);
  put('city', bits.where((b) => RegExp(r'^[A-Z][A-Za-z .]+(, [A-Z][A-Za-z .]+)+$').hasMatch(b) && b != out['name']).firstOrNull);

  final di = lines.indexWhere((l) => _i(r"\b(b\.? ?tech|b\.? ?e\b\.?|bachelor|b\.? ?sc|bca|mca|m\.? ?tech|master|m\.? ?sc|diploma)").hasMatch(l) && !_i(r'seeking|summary|developer \(').hasMatch(l), cut > 0 ? cut : 0);
  if (di >= 0) {
    final l = lines[di];
    put('degree', l.split(RegExp(r',|\||\s[–-]\s|\(|\s(?=(?:(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\.? )?20\d\d)')).first);
    // The dates or the college can sit on the lines around it.
    final near = lines.sublist(di, di + 3 > lines.length ? lines.length : di + 3);
    for (final n in near) {
      final c = RegExp(r'[^,|\d]*\b(?:College|University|Institute|School of)\b[^,|(\d]*').firstMatch(n)?[0];
      if (c != null) {
        put('college', c.replaceAll(RegExp(r'^[\s–-]+|[\s–-]+$'), ''));
        break;
      }
    }
    for (final n in near) {
      final y = RegExp(r'\b20\d\d\b').allMatches(n).lastOrNull?[0];
      if (y != null) {
        put('gradYear', y);
        break;
      }
    }
  }
  put('cgpa', _i(r'\bC?GPA\b\s*[:\-–]?\s*(\d{1,2}(?:\.\d+)?)').firstMatch(all)?[1]);

  final si = lines.indexWhere((l) => l.length < 45 && _i(r'\b(skills|competencies)\b').hasMatch(l) && _head.hasMatch(l));
  if (si >= 0) {
    final skills = <String>{};
    for (final l in lines.skip(si + 1)) {
      if (_head.hasMatch(l)) break;
      // Commas inside brackets belong to one skill.
      final list = l.replaceFirst(RegExp(r'^[A-Z][\w &/]{1,28}:\s*'), '').replaceFirst(_label, '').replaceAll(RegExp(r'\([^)]*\)'), '');
      skills.addAll(list.split(RegExp(r'\s*[,;•|]\s*')).map((s) => s.trim()).where((s) => s.length > 1 && s.length < 28).take(4));
    }
    put('skills', skills.take(16).join(', '));
  }
  return out;
}
