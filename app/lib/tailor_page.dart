import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'apply_browser.dart';
import 'ask_ai.dart';
import 'compose.dart';
import 'job_text.dart';
import 'kit.dart';
import 'kit_page.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';

/// The message for Claude or Gemini, with your best matching resume when a style file is imported.
String promptFor(Store s, Job j, String description) {
  final kit = s.kit, d = kit?.write(j, description);
  return applyPrompt(j, description, resume: d?.resume ?? s.resumeText, email: d?.email ?? '', style: kit?.s('style') ?? '');
}

/// The description on the job's own page, or nothing when the site doesn't share it.
Future<String> readDescription(Job j) async {
  if (j.url == null || kIsWeb) return '';
  try {
    final r = await http.get(j.url!, headers: {'Accept': 'text/html'}).timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) return await compute(descriptionFrom, utf8.decode(r.bodyBytes, allowMalformed: true));
  } catch (_) {
    // the page can still be opened by hand
  }
  return '';
}

class TailorPage extends StatefulWidget {
  const TailorPage({super.key, required this.store, required this.job, this.description});
  final Store store;
  final Job job;
  final String? description;
  @override
  State<TailorPage> createState() => _TailorPageState();
}

class _TailorPageState extends State<TailorPage> {
  late final _text = TextEditingController(text: widget.description ?? widget.store.descriptions[widget.job.key] ?? widget.job.details);
  bool _loading = false;
  List<MailFile> _files = const [];
  String? _note;
  Job get j => widget.job;

  @override
  void initState() {
    super.initState();
    if (_text.text.trim().length < 200) _read();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (j.url == null) return;
    if (kIsWeb) return setState(() => _note = 'Browsers don’t let one site read another. Open the listing, copy its description and paste it here. The Android app does this for you.');
    setState(() => _loading = true);
    final got = await readDescription(j);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _note = got.isEmpty ? 'This site doesn’t share its text directly. Open the listing here, then tap “Use this page”.' : null;
      if (got.isNotEmpty) _text.text = widget.store.descriptions[j.key] = got;
    });
  }

  Future<void> _open() async {
    if (!canFill) {
      await launchUrl(j.url!, mode: LaunchMode.externalApplication);
      return;
    }
    final t = await Navigator.of(context).push(MaterialPageRoute<String>(builder: (_) => ApplyBrowser(store: widget.store, job: j, reading: true)));
    if (t != null && mounted) {
      setState(() {
        _note = null;
        _text.text = widget.store.descriptions[j.key] = t;
      });
    }
  }

  Future<void> _compose() async {
    try {
      final ok = await composeFor(widget.store, j, description: _text.text, extra: _files);
      if (mounted && (!ok || !canFill)) toast(context, ok ? 'Attach your resume in Gmail. Websites can’t attach files for you.' : 'Couldn’t open Gmail.');
    } catch (e) {
      if (mounted) toast(context, 'Couldn’t open Gmail: ${e is PlatformException ? e.message : e}');
    }
  }

  void _ask(Ai ai) => askAi(context, ai, promptFor(widget.store, j, _text.text));

  /// A link can't put text into a chat that already exists, so the message is copied for pasting.
  Future<void> _myChat() async {
    await Clipboard.setData(ClipboardData(text: promptFor(widget.store, j, _text.text)));
    final ok = await launchUrl(Uri.parse(widget.store.claudeChat), mode: LaunchMode.externalApplication);
    if (mounted) toast(context, ok ? 'Message copied. Paste it into your chat.' : 'Couldn’t open Claude. The message is copied.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final s = widget.store, chat = s.claudeChat.isNotEmpty;
          return Scaffold(
            appBar: AppBar(backgroundColor: C.bg, title: Text('Prepare application', style: context.t.titleLarge)),
            bottomNavigationBar: s.kit == null
                ? null
                : BottomActions(
                    child: FilledButton(
                        onPressed: _loading ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DraftPage(store: s, job: j, description: _text.text, files: _files))),
                        child: const Text('Write my application'))),
            body: Page640(children: [
              Text(j.title, style: context.t.headlineSmall),
              const SizedBox(height: 6),
              Text('${j.company}, ${j.location}', style: context.t.bodySmall),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: Text('Job description', style: context.t.titleLarge)),
                if (_loading) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) else if (j.url != null) TextButton(onPressed: _open, child: const Text('Open listing')),
              ]),
              if (_note != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_note!, style: context.t.bodySmall?.copyWith(color: C.amber))),
              const SizedBox(height: 4),
              TextField(controller: _text, minLines: 5, maxLines: 7, decoration: InputDecoration(hintText: _loading ? 'Reading the listing…' : 'Paste the job description here')),
              const SizedBox(height: 16),
              if (s.resumeText.isEmpty && s.kit == null)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Tip: add your CV or resume text under Me, and the message includes it.', style: context.t.bodySmall)),
              AiButtons(store: s, filled: s.kit == null, onAsk: _loading ? null : _ask),
              const SizedBox(height: 8),
              Text('Opens a new chat that reads the job link, then makes one email and one resume PDF in your design. You press send.', style: context.t.bodySmall),
              const SizedBox(height: 20),
              Semantics(
                link: true,
                child: Panel(
                  onTap: _loading ? null : _compose,
                  child: Row(children: [
                    const Icon(Icons.mail_outline_rounded, color: C.accent),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Compose email in Gmail', style: context.t.titleMedium),
                      Text(s.pf('email').isEmpty ? 'Add your email under Me to choose the account' : 'From ${s.pf('email')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.bodySmall),
                    ])),
                    const Icon(Icons.open_in_new_rounded, size: 20, color: C.dim),
                  ]),
                ),
              ),
              if (canFill) ...[
                const SizedBox(height: 10),
                MoreFiles(files: _files, onChanged: (v) => setState(() => _files = v)),
                const SizedBox(height: 6),
                Text(s.kit != null || s.cvPath != null ? 'Your resume is attached for you. Add anything else here.' : 'Add your resume here, or save your CV under Me to attach it every time.', style: context.t.bodySmall),
              ],
              if (s.assistant != 'gemini') ...[
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(onPressed: _loading ? null : () => chat ? _myChat() : editChatLink(context, s), child: Text(chat ? 'Copy and open my Claude chat' : 'Use one Claude chat for every job'))),
              if (chat) Center(child: TextButton(onPressed: () => editChatLink(context, s), child: const Text('Change chat'))),
              ],
            ]),
          );
        },
      );
}

/// Only claude.ai chats and projects are accepted. Returns null when the text is neither.
String? claudeLink(String s) {
  final u = Uri.tryParse(s.trim());
  final ok = u != null && u.scheme == 'https' && u.host == 'claude.ai' && RegExp(r'^/(chat|project)/[\w-]+$').hasMatch(u.path);
  return ok ? 'https://claude.ai${u.path}' : null;
}

Future<void> editChatLink(BuildContext context, Store store) async {
  final c = TextEditingController(text: store.claudeChat);
  final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
            backgroundColor: C.card,
            title: Text('Your Claude chat', style: context.t.titleLarge),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Open the chat or project on claude.ai, copy its link and paste it here.', style: context.t.bodySmall),
              const SizedBox(height: 12),
              TextField(controller: c, autofocus: true, keyboardType: TextInputType.url, decoration: const InputDecoration(fillColor: C.raised, hintText: 'https://claude.ai/chat/…')),
            ]),
            actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Save'))],
          ));
  if (v == null || !context.mounted) return;
  final link = v.trim().isEmpty ? '' : claudeLink(v);
  if (link == null) return toast(context, 'That isn’t a claude.ai chat or project link.');
  store.claudeChat = link;
}

void openTailor(BuildContext context, Store store, Job j) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TailorPage(store: store, job: j)));
