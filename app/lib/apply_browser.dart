import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'apply.dart';
import 'autofill.dart';
import 'job_text.dart';
import 'rules.dart';
import 'store.dart';
import 'tailor_page.dart';
import 'theme.dart';

/// The application page inside the app, with a button that fills in your saved details. You always submit it yourself.
class ApplyBrowser extends StatefulWidget {
  const ApplyBrowser({super.key, required this.store, required this.job, this.reading = false});
  final Store store;
  final Job job;

  /// Opened only to read the job description: pops with the page's text.
  final bool reading;
  @override
  State<ApplyBrowser> createState() => _ApplyBrowserState();
}

class _ApplyBrowserState extends State<ApplyBrowser> {
  late final WebViewController _web;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => mounted ? setState(() => _progress = p) : null,
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u == null || u.scheme == 'http' || u.scheme == 'https' || u.scheme == 'about' || u.scheme == 'blob' || u.scheme == 'data') return NavigationDecision.navigate;
          if (u.scheme == 'mailto' || u.scheme == 'tel') launchUrl(u);
          return NavigationDecision.prevent;
        },
      ))
      ..loadRequest(widget.job.url!);
    final p = _web.platform;
    if (p is AndroidWebViewController) {
      p.setOnShowFileSelector((_) async {
        final cv = widget.store.cvPath;
        if (cv == null) {
          if (mounted) toast(context, 'Add your CV under Me first. It is then attached here for you.');
          return [];
        }
        if (mounted) toast(context, 'Attached your saved CV');
        return [Uri.file(cv).toString()];
      });
    }
  }

  Future<void> _fill() async {
    if (!widget.store.profileReady) return toast(context, 'Add your name, email and phone under Me first.');
    try {
      final r = await _web.runJavaScriptReturningResult(autofillScript(widget.store.profile, widget.store.noteFor(widget.job)));
      final n = num.tryParse('$r')?.toInt() ?? 0;
      if (mounted) toast(context, n > 0 ? 'Filled $n ${n == 1 ? 'field' : 'fields'}. Check them, then submit.' : 'No empty fields to fill here. Open the form first, or copy from “Details”.');
    } catch (_) {
      if (mounted) toast(context, 'This page doesn’t allow filling. Copy from “Details” instead.');
    }
  }

  Future<void> _tailor() async {
    var text = '';
    try {
      final r = await _web.runJavaScriptReturningResult('document.documentElement.outerHTML');
      final s = '$r';
      text = await compute(descriptionFrom, s.startsWith('"') ? jsonDecode(s) as String : s);
    } catch (_) {
      // the message below covers it
    }
    if (!mounted) return;
    if (text.isEmpty) return toast(context, 'No description found on this page. Open the full listing, then try again.');
    if (widget.reading) return Navigator.of(context).pop(text);
    widget.store.descriptions[widget.job.key] = text;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TailorPage(store: widget.store, job: widget.job, description: text)));
  }

  void _details() => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: CopyKit(store: widget.store, job: widget.job))));

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) async {
          if (did) return;
          final nav = Navigator.of(context);
          await _web.canGoBack() ? await _web.goBack() : nav.pop();
        },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: C.bg,
            leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).pop()),
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.job.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.titleMedium),
              Text(widget.job.company, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.bodySmall),
            ]),
            actions: [IconButton(tooltip: 'Open in browser', icon: const Icon(Icons.open_in_new_rounded), onPressed: () => launchUrl(widget.job.url!, mode: LaunchMode.externalApplication))],
            bottom: PreferredSize(preferredSize: const Size.fromHeight(2), child: _progress < 100 ? LinearProgressIndicator(value: _progress / 100, minHeight: 2) : const SizedBox(height: 2)),
          ),
          body: WebViewWidget(controller: _web),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: widget.reading ? FilledButton(onPressed: _tailor, child: const Text('Use this page')) : Row(children: [
                Expanded(child: FilledButton.icon(onPressed: _fill, icon: const Icon(Icons.auto_fix_high_rounded, size: 20), label: const Text('Fill my details'))),
                const SizedBox(width: 10),
                OutlinedButton(onPressed: _details, child: const Text('Details')),
                const SizedBox(width: 4),
                IconButton(tooltip: 'Tailor resume', onPressed: _tailor, icon: const Icon(Icons.description_outlined)),
              ]),
            ),
          ),
        ),
      );
}
