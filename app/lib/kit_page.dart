import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'ask_ai.dart';
import 'compose.dart';
import 'kit.dart';
import 'kit_pdf.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';

const _ch = MethodChannel('job_radar/install');

Future<void> importKit(BuildContext context, Store store) async {
  try {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['json']);
    if (f == null) return;
    store.setKit(Kit.check(jsonDecode(utf8.decode(await f.readAsBytes()))));
    if (context.mounted) toast(context, 'Your application style is ready.');
  } on FormatException catch (e) {
    if (context.mounted) toast(context, e.message);
  } catch (e) {
    if (context.mounted) toast(context, 'Couldn’t read that file: $e');
  }
}

/// Edit the wording and resumes every application starts from.
class KitPage extends StatelessWidget {
  const KitPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final k = store.kit!;
    Widget gap(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 12), child: Text(t, style: context.t.titleLarge));
    Widget field(String key, int lines) => TextFormField(initialValue: k.s(key), minLines: 1, maxLines: lines, onChanged: (v) => store.setKit({...store.kit!.data, key: v}));
    return Scaffold(
      appBar: AppBar(backgroundColor: C.bg, title: Text('Application style', style: context.t.titleLarge)),
      body: Page640(children: [
        Text('Every application starts from this. {role}, {company}, {focus} and {highlights} are filled in for each job. It syncs with your own account.', style: context.t.bodySmall),
        gap('Subject'),
        field('subject', 2),
        gap('Email'),
        field('email', 18),
        gap('Cover letter'),
        field('letter', 22),
        gap('Style notes for Claude'),
        field('style', 14),
        for (final (i, r) in k.resumes.indexed) ...[
          gap('Resume: ${r['name']}'),
          TextFormField(
              initialValue: '${r['text']}',
              minLines: 4,
              maxLines: 14,
              onChanged: (v) => store.setKit({...store.kit!.data, 'resumes': [for (final (n, x) in store.kit!.resumes.indexed) n == i ? {...x, 'text': v} : x]})),
        ],
      ]),
    );
  }
}

/// One job's email, cover letter and resume: written on the device, editable, ready to send.
class DraftPage extends StatefulWidget {
  const DraftPage({super.key, required this.store, required this.job, required this.description, this.files = const []});
  final Store store;
  final Job job;
  final String description;
  final List<MailFile> files;
  @override
  State<DraftPage> createState() => _DraftPageState();
}

class _DraftPageState extends State<DraftPage> {
  Kit get k => widget.store.kit!;
  Job get j => widget.job;
  late Draft _d = k.write(j, widget.description);
  late final _to = TextEditingController(text: applyEmail('${widget.description}\n${j.details}'));
  late final _subject = TextEditingController(text: _d.subject), _email = TextEditingController(text: _d.email);
  late final _letter = TextEditingController(text: _d.letter), _resume = TextEditingController(text: _d.resume);
  int _part = 0;
  bool _attachLetter = true, _busy = false;
  late List<MailFile> _more = widget.files;

  @override
  void dispose() {
    for (final c in [_to, _subject, _email, _letter, _resume]) {
      c.dispose();
    }
    super.dispose();
  }

  Draft get _now => (subject: _subject.text, email: _email.text, letter: _letter.text, resume: _resume.text, resumeName: _d.resumeName);

  Future<(String, Uint8List)> _resumeFile() async {
    final r = await resumePdf(_resume.text);
    if (r.pages > 1 && mounted) toast(context, 'The resume is ${r.pages} pages long. Shorten it to fit one.');
    return (kitFileName(k, cleanRole(j.title), 'Resume'), r.bytes);
  }

  Future<(String, Uint8List)> _letterFile() async {
    final t = DateTime.now();
    const m = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final bytes = await letterPdf(name: k.name, contact: [for (final c in (k.data['contact'] as List?) ?? const []) '$c'], date: '${m[t.month - 1]} ${t.day}, ${t.year}', company: j.company, to: _to.text.trim(), body: _letter.text);
    return (kitFileName(k, cleanRole(j.title), 'Cover Letter'), bytes);
  }

  Future<List<String>> _write(List<(String, Uint8List)> files) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/mail');
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    return [for (final (n, b) in files) (await File('${dir.path}/$n').writeAsBytes(b)).path];
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, 'That didn’t work: ${e is PlatformException ? e.message : e}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mail() => _run(() async {
        final ok = await composeMail(widget.store,
            to: _to.text.trim(), subject: _subject.text, body: _email.text, files: canFill ? [await _resumeFile(), if (_attachLetter) await _letterFile(), ..._more] : const []);
        if (mounted && (!ok || !canFill)) toast(context, ok ? 'Save the PDFs and attach them. Websites can’t attach files for you.' : 'Couldn’t open Gmail.');
      });

  Future<void> _pdf(Future<(String, Uint8List)> Function() make, {bool save = false}) => _run(() async {
        final f = await make();
        if (save || !canFill) {
          final at = await FilePicker.saveFile(fileName: f.$1, bytes: f.$2);
          if (at != null && mounted) toast(context, 'Saved ${f.$1}');
        } else {
          await _ch.invokeMethod('view', {'path': (await _write([f])).single});
        }
      });

  /// Forms in the in-app browser then attach this resume.
  Future<void> _useForForms() => _run(() async {
        final f = await _resumeFile();
        final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/tailored');
        if (await dir.exists()) await dir.delete(recursive: true);
        await dir.create(recursive: true);
        widget.store.cvPath = (await File('${dir.path}/${f.$1}').writeAsBytes(f.$2)).path;
        if (mounted) toast(context, 'Forms will now attach this resume. Change it under Me.');
      });

  Future<void> _ask(Ai ai) => _run(() async {
        final prompt = applyPrompt(j, widget.description, resume: _now.resume, email: _now.email, style: k.s('style')), chat = widget.store.claudeChat;
        if (ai == Ai.gemini || chat.isEmpty) return askAi(context, ai, prompt, then: 'Press send, then copy the whole reply.');
        await Clipboard.setData(ClipboardData(text: prompt));
        final ok = await launchUrl(Uri.parse(chat), mode: LaunchMode.externalApplication);
        if (mounted) toast(context, ok ? 'Message copied. Paste it in your chat and send, then copy the whole reply.' : 'Couldn’t open Claude. The message is copied.');
      });

  Future<void> _paste() async {
    final r = readReply((await Clipboard.getData('text/plain'))?.text ?? '', _now);
    if (!mounted) return;
    if (r == null) return toast(context, 'Copy the whole reply first, including the === lines.');
    setState(() {
      _d = r;
      _subject.text = r.subject;
      _email.text = r.email;
      _letter.text = r.letter;
      _resume.text = r.resume;
    });
    toast(context, 'Updated from the reply. Check it before you send.');
  }

  @override
  Widget build(BuildContext context) {
    Widget btn(String t, VoidCallback f) => OutlinedButton(onPressed: _busy ? null : f, child: Text(t));
    final part = [
      [
        TextField(controller: _to, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'To', hintText: 'No address in the listing')),
        const SizedBox(height: 18),
        TextField(controller: _subject, decoration: const InputDecoration(labelText: 'Subject')),
        const SizedBox(height: 18),
        TextField(controller: _email, minLines: 10, maxLines: 30),
        const SizedBox(height: 18),
        Text('Attachments', style: context.t.titleMedium),
        const SizedBox(height: 4),
        Text(canFill ? 'Your tailored resume is always attached.' : 'Websites can’t attach files. Save the PDFs and add them in Gmail.', style: context.t.bodySmall),
        if (canFill) SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 4), title: Text('Cover letter', style: context.t.bodyMedium), value: _attachLetter, onChanged: (v) => setState(() => _attachLetter = v)),
        if (canFill) MoreFiles(files: _more, onChanged: (v) => setState(() => _more = v)),
        const SizedBox(height: 14),
        btn('Copy email', () => copy(context, 'Email', _email.text)),
      ],
      [
        TextField(controller: _letter, minLines: 12, maxLines: 34),
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : () => _pdf(_letterFile), child: Text(canFill ? 'View PDF' : 'Save PDF')),
        if (canFill) ...[const SizedBox(height: 10), btn('Save PDF', () => _pdf(_letterFile, save: true))],
      ],
      [
        Text('From your ${_d.resumeName} resume', style: context.t.bodySmall),
        const SizedBox(height: 8),
        TextField(controller: _resume, minLines: 12, maxLines: 34),
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : () => _pdf(_resumeFile), child: Text(canFill ? 'View PDF' : 'Save PDF')),
        if (canFill) ...[
          const SizedBox(height: 10),
          btn('Save PDF', () => _pdf(_resumeFile, save: true)),
          const SizedBox(height: 10),
          btn('Attach this resume to forms', _useForForms),
        ],
      ],
    ][_part];
    return Scaffold(
      appBar: AppBar(backgroundColor: C.bg, title: Text('Your application', style: context.t.titleLarge)),
      bottomNavigationBar: BottomActions(child: FilledButton(onPressed: _busy ? null : _mail, child: Text(canFill ? 'Open in Gmail with files' : 'Open in Gmail'))),
      body: Page640(children: [
        Text(j.title, style: context.t.headlineSmall),
        const SizedBox(height: 6),
        Text('${j.company}, ${j.location}', style: context.t.bodySmall),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, t) in const ['Email', 'Cover letter', 'Resume'].indexed) ChoiceChip(label: Text(t), selected: _part == i, onSelected: (_) => setState(() => _part = i)),
        ]),
        const SizedBox(height: 16),
        Column(key: ValueKey(_part), crossAxisAlignment: CrossAxisAlignment.stretch, children: part),
        Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 8), child: Text('Fine-tune with ${Ai.chosen(widget.store).map((a) => a.label).join(' or ')}', style: context.t.titleLarge)),
        Text('The chat gets the job, your style and these drafts. Copy the reply, then bring it back here.', style: context.t.bodySmall),
        const SizedBox(height: 12),
        AiButtons(store: widget.store, onAsk: _busy ? null : _ask),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: btn('Paste the reply', _paste)),
      ]),
    );
  }
}
