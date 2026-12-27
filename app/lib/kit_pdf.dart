import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _navy = PdfColor.fromInt(0xFF111833), _grey = PdfColor.fromInt(0xFF69748C), _rule = PdfColor.fromInt(0xFFDFE2EA);

Future<pw.ThemeData> _theme() async {
  Future<pw.Font> f(String s) async => pw.Font.ttf(await rootBundle.load('assets/fonts/LiberationSans-$s.ttf'));
  return pw.ThemeData.withFont(base: await f('Regular'), bold: await f('Bold'), italic: await f('Italic'), boldItalic: await f('BoldItalic'));
}

/// `**bold**` and `*italic*`.
List<pw.InlineSpan> _spans(String s) => [
      for (final m in RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*|([^*]+|\*)').allMatches(s))
        if (m[1] != null)
          pw.TextSpan(text: m[1], style: pw.TextStyle(fontWeight: pw.FontWeight.bold))
        else if (m[2] != null)
          pw.TextSpan(text: m[2], style: pw.TextStyle(fontStyle: pw.FontStyle.italic))
        else
          pw.TextSpan(text: m[3]),
    ];

/// One-page resume. `#` name, `##` section, `###` entry (text after `>>` goes right), `-` point.
/// The text shrinks a little when needed to stay on one page.
Future<({Uint8List bytes, int pages})> resumePdf(String text) async {
  final theme = await _theme();
  late ({Uint8List bytes, int pages}) out;
  for (final size in const [9.4, 9.1, 8.8, 8.5, 8.2, 7.9]) {
    out = await _resume(text, theme, size);
    if (out.pages == 1) break;
  }
  return out;
}

Future<({Uint8List bytes, int pages})> _resume(String text, pw.ThemeData theme, double size) async {
  final style = pw.TextStyle(fontSize: size, lineSpacing: size * .17);
  pw.Widget rich(String s, {pw.TextAlign align = pw.TextAlign.left}) => pw.RichText(textAlign: align, text: pw.TextSpan(style: style, children: _spans(s)));
  final out = <pw.Widget>[];
  var head = false;
  for (final raw in text.split('\n')) {
    final l = raw.trim();
    if (l.isEmpty) continue;
    if (l.startsWith('### ')) {
      final p = l.substring(4).split('>>');
      out.add(pw.Padding(
          padding: pw.EdgeInsets.only(top: size * .3, bottom: size * .12),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Expanded(child: rich(p[0].trim())), if (p.length > 1) pw.Padding(padding: const pw.EdgeInsets.only(left: 8), child: rich(p[1].trim()))])));
    } else if (l.startsWith('## ')) {
      head = false;
      out.add(pw.Container(
        margin: pw.EdgeInsets.only(top: size * .85, bottom: size * .5),
        padding: pw.EdgeInsets.only(bottom: size * .35),
        width: double.infinity,
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .6))),
        child: pw.Text(l.substring(3).toUpperCase(), style: style.copyWith(fontWeight: pw.FontWeight.bold)),
      ));
    } else if (l.startsWith('# ')) {
      head = true;
      out.add(pw.Center(child: pw.Text(l.substring(2), style: pw.TextStyle(fontSize: size * 1.75, fontWeight: pw.FontWeight.bold))));
    } else if (RegExp(r'^[-–•] ').hasMatch(l)) {
      out.add(pw.Padding(
          padding: pw.EdgeInsets.only(bottom: size * .1),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.SizedBox(width: size * 1.15, child: pw.Text('–', style: style)), pw.Expanded(child: rich(l.substring(2)))])));
    } else if (head) {
      out.add(pw.Padding(padding: pw.EdgeInsets.only(top: size * .4), child: pw.Center(child: pw.Text(l, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: size * .93)))));
    } else {
      out.add(pw.Padding(padding: pw.EdgeInsets.only(bottom: size * .1), child: rich(l, align: l.length > 160 ? pw.TextAlign.justify : pw.TextAlign.left)));
    }
  }
  final doc = pw.Document(theme: theme);
  doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.fromLTRB(36, 28, 36, 26), build: (_) => out));
  final bytes = await doc.save();
  return (bytes: bytes, pages: doc.document.pdfPageList.pages.length);
}

/// Cover letter in the user's layout: name, contact lines, rule, date, recipient, body.
Future<Uint8List> letterPdf({required String name, required List<String> contact, required String date, required String company, required String to, required String body}) async {
  const style = pw.TextStyle(fontSize: 10.5, lineSpacing: 4, color: _navy);
  final bold = style.copyWith(fontWeight: pw.FontWeight.bold), small = style.copyWith(fontSize: 9.5, color: _grey);
  final doc = pw.Document(theme: await _theme());
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(66, 60, 66, 50),
    build: (_) => [
      pw.Text(name, style: bold.copyWith(fontSize: 22)),
      pw.SizedBox(height: 12),
      for (final c in contact) pw.Text(c, style: small),
      pw.Container(margin: const pw.EdgeInsets.symmetric(vertical: 18), height: 2, color: _rule),
      pw.Text(date, style: bold),
      pw.SizedBox(height: 16),
      pw.Text('Hiring Team', style: bold),
      if (company.isNotEmpty) pw.Text(company, style: style),
      if (to.isNotEmpty) pw.Text(to, style: style),
      pw.SizedBox(height: 18),
      for (final p in body.trim().split(RegExp(r'\n\s*\n')))
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 11),
          // Single line breaks matter in the sign-off, not inside a paragraph.
          child: p.length < 120 ? pw.Text(p, style: style) : pw.Text(p.replaceAll(RegExp(r'\s*\n\s*'), ' '), style: style, textAlign: pw.TextAlign.justify),
        ),
    ],
  ));
  return doc.save();
}
