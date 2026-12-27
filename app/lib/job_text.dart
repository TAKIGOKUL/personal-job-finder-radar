import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

const maxDescription = 7000;

/// The job description in a web page: the page's own JobPosting data when it has it, otherwise its main text.
/// Returns '' when there is too little text to be a description.
String descriptionFrom(String page) {
  final doc = html.parse(page);
  for (final s in doc.querySelectorAll('script[type="application/ld+json"]')) {
    try {
      final p = _posting(jsonDecode(s.text));
      if (p == null) continue;
      final extra = [
        for (final (k, label) in const [('skills', 'Skills'), ('qualifications', 'Qualifications'), ('experienceRequirements', 'Experience'), ('educationRequirements', 'Education'), ('responsibilities', 'Responsibilities')])
          if (p[k] is String && (p[k] as String).trim().isNotEmpty) '$label: ${plainText(p[k] as String)}',
      ];
      final t = tidy([plainText('${p['description'] ?? ''}'), ...extra].join('\n\n'));
      if (t.length >= 200) return t;
    } on FormatException {
      continue; // broken data on the page
    }
  }
  doc.querySelectorAll('script,style,noscript,svg,header,footer,nav,form,iframe,select').forEach((e) => e.remove());
  final root = doc.querySelector('main') ?? doc.querySelector('article') ?? doc.body;
  final t = root == null ? '' : tidy(_text(root));
  return t.length >= 300 ? t : '';
}

Map<String, dynamic>? _posting(Object? d) {
  if (d is List) return d.map(_posting).nonNulls.firstOrNull;
  if (d is! Map<String, dynamic>) return null;
  final t = d['@type'];
  if (t == 'JobPosting' || t is List && t.contains('JobPosting')) return d;
  return _posting(d['@graph']);
}

/// Some sites escape the HTML inside their data, so it is read twice.
String plainText(String s) {
  var t = _text(html.parseFragment(s));
  if (RegExp(r'</?(p|li|ul|br|div|strong|b)\b', caseSensitive: false).hasMatch(t)) t = _text(html.parseFragment(t));
  return t;
}

const _blocks = {'p', 'div', 'li', 'ul', 'ol', 'br', 'tr', 'section', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'dt', 'dd', 'table'};
String _text(Node n) {
  final b = StringBuffer();
  void walk(Node n) {
    if (n is Text) b.write(n.text);
    final block = n is Element && _blocks.contains(n.localName);
    if (block) b.write(n.localName == 'li' ? '\n• ' : '\n');
    n.nodes.forEach(walk);
    if (block) b.write('\n');
  }

  walk(n);
  return b.toString();
}

String tidy(String s) {
  final lines = s.replaceAll('\u00A0', ' ').split('\n').map((l) => l.replaceAll(RegExp(r'[ \t\r]+'), ' ').trim()).where((l) => l.isNotEmpty && l != '•');
  final t = lines.join('\n');
  return t.length <= maxDescription ? t : '${t.substring(0, maxDescription).trimRight()}…';
}
