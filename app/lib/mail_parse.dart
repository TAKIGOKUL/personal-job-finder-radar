/// Turns job-alert emails into jobs, on the device. Only links that are really in the email are kept.
library;

import 'dart:convert';

import 'referrals.dart' show toDate;
import 'scraper_rules.g.dart';

final Map<String, dynamic> _r = jsonDecode(scraperRulesJson) as Map<String, dynamic>;
RegExp _i(String s) => RegExp(s, caseSensitive: false);
final _cats = [for (final c in _r['cats'] as List) (c[0] as String, _i(c[1] as String))];
final _nonTech = _i(_r['nonTech'] as String), _senior = _i(_r['senior'] as String), _fresh = _i(_r['fresh'] as String);
final _techWord = _i(r'engineer|developer|software|data|ai\b|ml\b|design|analyst');

String categoryOf(String title) =>
    _nonTech.hasMatch(title) && !_techWord.hasMatch(title) ? 'Other' : _cats.where((c) => c.$2.hasMatch(title)).firstOrNull?.$1 ?? 'Other';

int? monthlyPay(String text) {
  final t = text.toLowerCase().replaceAll(',', '');
  final m = RegExp(r'(\d+(?:\.\d+)?)\s*(k|l|lpa|lakh|lac)?').firstMatch(t);
  if (m == null || !RegExp(r'₹|inr|rs|lpa|lakh').hasMatch(t)) return null;
  var v = double.parse(m[1]!);
  final unit = m[2] ?? '';
  if (unit.startsWith('l') || t.contains('lpa') || t.contains('lakh')) return v * 100000 ~/ 12;
  if (unit == 'k') v *= 1000;
  if (v < 1000) return null;
  return RegExp(r'year|annum|p\.a').hasMatch(t) ? v ~/ 12 : v.toInt();
}

/// The public address of a job link, without the tracking that ties it to a mailbox. Null when it isn't a job link.
(String, String)? cleanJobLink(String link) {
  final u = Uri.tryParse(link);
  if (u == null || !u.host.contains('.')) return null;
  final h = u.host;
  if (h.endsWith('indeed.com')) {
    final jk = u.queryParameters['jk'];
    return jk == null || !RegExp(r'^[0-9a-f]{8,}$').hasMatch(jk) ? null : ('https://in.indeed.com/viewjob?jk=$jk', 'Indeed');
  }
  if (h.endsWith('linkedin.com')) {
    final id = RegExp(r'/jobs/view/(?:[^/?]*-)?(\d{6,})').firstMatch(u.path)?[1];
    return id == null ? null : ('https://www.linkedin.com/jobs/view/$id', 'LinkedIn');
  }
  if (h.endsWith('wellfound.com')) {
    final s = u.queryParameters['job_listing_slug'];
    return s == null ? null : ('https://wellfound.com/jobs?job_listing_slug=${Uri.encodeQueryComponent(s)}', 'Wellfound');
  }
  final known = {'naukri.com': r'/job-listings-', 'internshala.com': r'/(internship|job)/detail/', 'foundit.in': r'/job/', 'unstop.com': r'/(jobs|internships)/', 'glassdoor.co.in': r'/job-listing/', 'instahyre.com': r'/job-\d+'};
  for (final e in known.entries) {
    if (h.endsWith(e.key) && RegExp(e.value).hasMatch(u.path)) return ('https://$h${u.path}', e.key.split('.').first.replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()));
  }
  return null;
}

final _link = RegExp(r'<?(https?://[^\s<>"\]]+)>?');
final _noise = _i(r'^(easily apply|actively hiring|learn more|view job:?|apply( now)?:?|new|promoted|see (all|matching).*|jobs? \d+.*|your job alert.*|this company is.*|\d+ (connections?|school).*|be an early.*|fast growing.*|apply with.*|-{3,}|={3,}|[•*·\s]*)$');
final _payLine = RegExp(r'[₹$€£]\s*\d');
final _expLine = _i(r'(\d+)\s*(?:[-–+]\s*\d*)?\s*(?:years?|yrs?) of exp');

/// Jobs in one alert email's plain text. [date] is when it arrived.
List<Map<String, dynamic>> jobsInEmail(String text, DateTime date) {
  final day = date.toUtc().toIso8601String().substring(0, 10);
  final out = <String, Map<String, dynamic>>{};
  var from = 0;
  for (final m in _link.allMatches(text)) {
    final link = cleanJobLink(m[1]!);
    // A non-job link ends whatever came before it, such as the heading.
    final block = text.substring(from, m.start);
    from = m.end;
    if (link == null) continue;
    final j = _job(block, link, day);
    if (j != null) out.putIfAbsent(link.$1, () => j);
  }
  return out.values.toList();
}

Map<String, dynamic>? _job(String block, (String, String) link, String day) {
  final (url, site) = link;
  final lines = block.replaceAll('\r', '').split('\n').map((l) => l.trim()).toList();
  // Indeed and LinkedIn list each job as one paragraph; Wellfound spreads it over several.
  List<String> use;
  if (site == 'Wellfound') {
    final at = lines.lastIndexWhere((l) => RegExp(r'/ [\d,]+(-[\d,]+|\+)? Employees').hasMatch(l));
    if (at < 1) return null;
    final title = lines.sublist(0, at).lastWhere((l) => l.isNotEmpty, orElse: () => '');
    use = [title, ...lines.sublist(at).where((l) => l.isNotEmpty)];
  } else {
    final paras = <List<String>>[[]];
    for (final l in lines) {
      l.isEmpty ? paras.add([]) : paras.last.add(l);
    }
    final real = paras.map((p) => p.where((l) => !_noise.hasMatch(l)).toList()).where((p) => p.isNotEmpty);
    use = real.where((p) => p.length >= 2).lastOrNull ?? const [];
  }
  if (use.length < 2 || use[0].length > 140) return null;
  final title = use[0];
  var company = use[1], location = '';
  final rest = use.sublist(2);
  if (site == 'Wellfound') {
    company = company.split(' / ').first;
    final info = rest.takeWhile((l) => !_i('^(actively|learn)').hasMatch(l)).join(' ').split('|').map((s) => s.trim()).toList();
    location = info.length > 1 ? info[1] : '';
  } else if (company.contains(' - ')) {
    final cut = company.lastIndexOf(' - ');
    (company, location) = (company.substring(0, cut).trim(), company.substring(cut + 3).trim());
  } else if (rest.isNotEmpty && rest[0].length < 80 && !_payLine.hasMatch(rest[0])) {
    location = rest[0];
  }
  final pay = rest.map((l) => l.split('|').first.trim()).where((l) => _payLine.hasMatch(l) && l.length < 60).firstOrNull;
  final info = rest.join(' '), exp = _expLine.firstMatch(info);
  final senior = _senior.hasMatch(title) || (exp != null && int.parse(exp[1]!) >= 2) || _i(r'\b([2-9]|1\d)\s*\+?\s*(?:[-–]\s*\d+\s*\+?\s*)?(years?|yrs?)\b').hasMatch(info);
  final fresh = _fresh.hasMatch(title) || (exp != null && int.parse(exp[1]!) == 0) || _i('fresher').hasMatch(info);
  final deadline = _i(r'(?:apply by|deadline|last date)\s*:?\s*(.{4,30})').firstMatch(info)?[1];
  return {
    'title': title, 'company': company, 'location': location.isEmpty ? 'India' : location, 'apply_url': url, 'source': '$site email',
    'posted_or_email_date': day, 'first_seen': day, 'category': categoryOf(title),
    if (senior) 'is_fresher': false else if (fresh) 'is_fresher': true,
    if (exp != null) 'experience_text': exp[0]!.replaceFirst('exp', 'experience'),
    if (pay != null) ...{'salary_text': pay, if (monthlyPay(pay) != null) ...{'salary_min_monthly_inr': monthlyPay(pay), 'salary_display': pay}},
    if (deadline != null) 'deadline': toDate(deadline, day),
  };
}

/// Mail that needs you: interviews, tests and answers to applications.
final _reply = _i(r'interview|shortlist|assessment|online test|coding (test|round|challenge)|your application|application (status|update|received)|offer letter|next (round|steps)|hiring process|hall ticket');
bool isReply(String subject) => _reply.hasMatch(subject) && !_i(r'interview (tips|questions|prep)|crack|course|webinar|job alert').hasMatch(subject);
