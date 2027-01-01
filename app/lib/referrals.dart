/// Reads pasted referral posts or a Telegram Desktop export. Nothing is uploaded.
library;

import 'dart:convert';

RegExp _i(String s, {bool m = false}) => RegExp(s, caseSensitive: false, multiLine: m);

final _cats = [
  ('Design', _i(r'\b(ui|ux|user (experience|interface)|graphics?|product|web(site)?|visual|motion|interaction|creative)\b.{0,25}\bdesign(er|ing)?\b(?!\s*engineer)')),
  ('Product', _i(r'\b(product|business) (data )?analysts?\b')),
  ('AI/ML', _i(r'\b(ai|ml|machine learning|deep learning|gen ?ai|generative|llm|nlp|computer vision|data scien\w*|artificial intelligence|mlops|prompt|agentic)\b')),
  ('Data', _i(r'\b(data (engineer|analyst|analytics|engineering)|analytics|business intelligence|bi|power bi|sql|etl|big data)\b')),
  ('DevOps/Cloud', _i(r'\b(devops|cloud|sre|site reliability|aws|azure|gcp|kubernetes|platform engineer|infrastructure|linux|unix|system(s)? (admin\w*|engineer)|network engineer|cyber ?security|security|technical support|it support|support engineer)\b')),
  ('Mobile', _i(r'\b(android|ios|flutter|react native|mobile|kotlin|swift)\b')),
  ('Web Dev', _i(r'\b(web|front[ -]?end|full[ -]?stack|react|angular|vue|node|php|laravel|mern|mean|django|wordpress|javascript|typescript|next\.?js)\b')),
  ('Software Dev', _i(r'\b(software|developer|development engineer|programmer|sde|swe|back[ -]?end|engineer|java|python|\.net|golang|rust|qa|quality assurance|test(er|ing)?|automation|embedded|firmware|technical)\b')),
];
final _nonTech = _i(r'\b(marketing|sales|recruit\w*|selection specialist|hr|human resources|finance|founder\S* office|project\/program|program manager|project manager|product (intern|growth|manag\w*)|business develop\w*|content writer)\b');
String _category(String role) => _nonTech.hasMatch(role) ? 'Other' : _cats.where((c) => c.$2.hasMatch(role)).firstOrNull?.$1 ?? 'Other';

int? _pay(String text) {
  final m = _i(r'(\d[\d,]*(?:\.\d+)?)\s*(k|l|lpa|lakhs?)?').firstMatch(text);
  if (m == null) return null;
  var v = double.parse(m[1]!.replaceAll(',', ''));
  if (_i(r'lpa|lakh|\bl\b').hasMatch(text)) return (v * 1e5 / 12).round();
  if (_i(r'\d\s*k\b').hasMatch(text)) v *= 1000;
  return (_i(r'year|annum|p\.?a\b').hasMatch(text) ? v / 12 : v).round();
}

const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const _mon = r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?';
final _label = _i(r'(?:last date(?: to (?:apply|register))?|deadline|apply (?:by|before|on or before)|closing date|closes on|registration (?:ends|closes|deadline)|walk[- ]?in(?: date| on)?|(?:hiring |recruitment )?drive(?: date| on)?|interview date)\W{0,3}(?:is|on)?\s*[:\-–]?\s*(.{4,40})');

/// Indian day-first dates; a missing year means the next such date.
String? toDate(String? text, String ref) {
  final s = (text ?? '').toLowerCase().replaceAll(',', ' ');
  final r = DateTime.parse('${ref}T00:00:00Z');
  int d, m;
  String? y;
  Match? x;
  if ((x = RegExp(r'\b(20\d\d)-(\d\d)-(\d\d)').firstMatch(s)) != null) {
    (y, m, d) = (x![1], int.parse(x[2]!), int.parse(x[3]!));
  } else if ((x = RegExp('\\b(\\d{1,2})(?:st|nd|rd|th)?[\\s\\-/.]*$_mon(?:[\\s\\-/.\']*(20\\d\\d)\\b|[\\-/.\']+(\\d\\d)\\b)?').firstMatch(s)) != null) {
    (d, m, y) = (int.parse(x![1]!), _months.indexOf(x[2]!) + 1, x[3] ?? x[4]);
  } else if ((x = RegExp('\\b$_mon\\s*(\\d{1,2})(?:st|nd|rd|th)?\\b(?:\\s*(20\\d\\d))?').firstMatch(s)) != null) {
    (m, d, y) = (_months.indexOf(x![1]!) + 1, int.parse(x[2]!), x[3]);
  } else if ((x = RegExp(r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-](20\d\d|\d\d)\b').firstMatch(s)) != null) {
    (d, m, y) = (int.parse(x![1]!), int.parse(x[2]!), x[3]);
  } else {
    return null;
  }
  DateTime? make(int yy) {
    final t = DateTime.utc(yy, m, d);
    return t.month == m && t.day == d ? t : null;
  }

  final oldest = r.subtract(const Duration(days: 60));
  DateTime? out;
  if (y == null) {
    out = make(r.year);
    if (out != null && out.isBefore(oldest)) out = make(r.year + 1);
  } else {
    final n = int.parse(y);
    out = make(n < 100 ? n + 2000 : n);
  }
  return out != null && !out.isBefore(oldest) && !out.isAfter(r.add(const Duration(days: 400))) ? out.toIso8601String().substring(0, 10) : null;
}

/// A year or more of experience asked for, or only batches of 2024 and earlier.
bool _wantsExperience(String text, String batch) {
  if (_i(r'\bfreshers?\b').hasMatch(text)) return false;
  for (final m in _i(r'(\d+(?:\.\d+)?)\s*(?:[-–]|to)?\s*(?:\d+(?:\.\d+)?)?\s*\+?\s*(?:years?|yrs?)\b').allMatches(text)) {
    if (_i(r'(months?|mos?)\s*(?:[-–]|to)\s*$').hasMatch(text.substring(0, m.start))) continue; // "6 months – 1 year"
    final after = text.substring(m.start, (m.start + 90).clamp(0, text.length));
    if (double.parse(m[1]!) >= 1 && _i(r'experience|background|\bin\b').hasMatch(after)) return true;
  }
  final years = RegExp(r'20\d\d').allMatches(batch).map((m) => int.parse(m[0]!));
  return years.isNotEmpty && years.reduce((a, b) => a > b ? a : b) <= 2024;
}

Map<String, dynamic>? _parsePost(String block, String date) {
  String field(String names) =>
      _i('^[^\\w\\n]*(?:$names)\\s*(?:[-–—:]+)\\s*(.+)\$', m: true).firstMatch(block)?[1]?.replaceAll(RegExp(r'\*+'), '').trim() ?? '';
  final company = field('Company(?: Name)?'), title = field('Role|Position|Job Title|Profile');
  if (company.isEmpty || title.isEmpty) return null;
  final batch = field('Batch|Eligible Batch|Passout'), location = field('Location|Job Location');
  final money = _i(r'^[^\w\n]*(Stipend|CTC|Salary|Package|Pay)\s*[-–—:]+\s*(.+)$', m: true).firstMatch(block);
  final lines = block.split('\n');
  final at = lines.indexWhere(_i(r'^[^\w]*(how to apply|apply (here|link|now|at))\b').hasMatch);
  final how = (at < 0 ? lines : lines.sublist(at)).join('\n').replaceFirst(_i(r'^[^\w]*how to apply\s*:?\s*'), '');
  final url = (_i(r'https?://[^\s<>"]+').firstMatch(how)?[0] ?? '').replaceFirst(RegExp(r'[).,]+$'), '');
  final mail = url.isNotEmpty ? '' : RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+').firstMatch(how)?[0] ?? '';
  final subject = _i('subject\\s*(?:line)?\\s*:?\\s*["“\']([^"”\'\\n]+)["”\']').firstMatch(how)?[1] ?? '';
  final skip = _i(r'^[^\w\n]*(Company(?: Name)?|Role|Position|Job Title|Profile|Batch|Eligible Batch|Passout|Stipend|CTC|Salary|Package|Pay|Location|Job Location)\s*[-–—:]');
  final body = lines.sublist(0, at < 0 ? lines.length : at).where((l) => !skip.hasMatch(l)).join('\n').trim();
  final steps = at < 0 || url.isNotEmpty ? '' : how.trim();
  final details = (body + (steps.isNotEmpty ? '\n\nHow to apply:\n$steps' : '')).trim();
  final intern = _i(r'\bintern(ship)?\b|trainee').hasMatch(title) || _i('stipend').hasMatch(money?[1] ?? '');
  String? deadline;
  for (final m in _label.allMatches(block)) {
    if ((deadline = toDate(m[1], date)) != null) break;
  }
  return {
    'title': title, 'company': company, 'location': location.isEmpty ? 'Location not listed' : location, 'category': _category(title),
    'experience_text': batch.isEmpty ? '' : 'Batch ${batch.replaceAll(RegExp(r'\s*/\s*'), '/')}',
    'salary_text': money == null ? '' : money[2]!.trim().replaceFirstMapped(RegExp(r'^\d'), (m) => '₹${m[0]}'),
    'salary_min_monthly_inr': money == null ? null : _pay(money[2]!),
    'job_type': intern ? 'Internship' : '', 'apply_url': url, 'apply_email': mail, 'apply_subject': subject,
    'deadline': deadline, 'details': details, 'needs_exp': _wantsExperience(details, batch),
    'first_seen': date, 'source': 'Referral group', 'referral': true,
  };
}

List<Map<String, dynamic>> _parseText(String text, String date) {
  final t = text.replaceAll(RegExp('\r\n?'), '\n').replaceAll(RegExp('[\u200B\u200E\u200F\u202F\uFEFF]'), '').replaceAll('\u00A0', ' ')
      .replaceAll(_i(r'^.*\breferral alert\b.*$', m: true), '');
  // Dart's split drops nothing for a lookahead, as in JavaScript.
  return t.split(_i(r'^(?=[^\w\n]*Company(?: Name)?\s*[-–—:])', m: true)).map((b) => _parsePost(b, date)).nonNulls.toList();
}

List<Map<String, dynamic>> parseReferrals(String input, String today) {
  Object? data;
  if (RegExp(r'^\s*\{').hasMatch(input)) {
    try {
      data = jsonDecode(input);
    } on FormatException {
      // plain text
    }
  }
  if (data is! Map || data['messages'] is! List) return _parseText(input, today);
  String flat(Object? t) => t is List ? t.map((p) => p is String ? p : '${(p as Map)['href'] ?? p['text'] ?? ''}').join() : '${t ?? ''}';
  return [
    for (final m in data['messages'] as List)
      ..._parseText(flat((m as Map)['text']), '${m['date'] ?? today}'.substring(0, 10)),
  ];
}
