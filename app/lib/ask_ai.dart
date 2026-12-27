import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'rules.dart';
import 'store.dart';
import 'tailor_page.dart';

/// The assistants a job can be handed to. You always press send yourself.
enum Ai {
  claude('Claude', 'com.anthropic.claude', 'https://claude.ai/new'),
  gemini('Gemini', 'com.google.android.apps.bard', 'https://gemini.google.com/app');

  const Ai(this.label, this.package, this.site);
  final String label, package, site;

  /// The ones chosen in Settings.
  static List<Ai> chosen(Store s) => [for (final a in values) if (s.assistant == 'both' || s.assistant == a.name) a];
}

/// Claude's site fills in the message from its link. Gemini's has no such link, and long links get cut off.
Uri aiLink(Ai ai, String prompt) {
  final q = Uri.encodeComponent(prompt);
  return Uri.parse(ai == Ai.claude && q.length < 12000 ? '${ai.site}?q=$q' : ai.site);
}

/// Opens [ai] with [prompt] in its message box: in its Android app when installed, else on its site.
Future<void> askAi(BuildContext context, Ai ai, String prompt, {String then = 'Check the message, then press send.'}) async {
  await Clipboard.setData(ClipboardData(text: prompt));
  if (canFill) {
    try {
      if (await const MethodChannel('job_radar/install').invokeMethod<bool>('share', {'package': ai.package, 'text': prompt}) == true) {
        if (context.mounted) toast(context, then);
        return;
      }
    } on PlatformException {
      // not installed: use the site
    }
  }
  final link = aiLink(ai, prompt);
  final ok = await launchUrl(link, mode: LaunchMode.externalApplication);
  if (context.mounted) toast(context, !ok ? 'Couldn’t open ${ai.label}. The message is copied.' : link.hasQuery ? then : 'Message copied. Paste it into ${ai.label}, then press send.');
}

/// Hands one job over from anywhere, reading its description first when it can.
Future<void> askAboutJob(BuildContext context, Store store, Job j, Ai ai) async {
  var text = store.descriptions[j.key] ?? j.details;
  if (text.trim().length < 200 && canFill) {
    toast(context, 'Reading the job description…');
    final got = await readDescription(j);
    if (got.isNotEmpty) text = store.descriptions[j.key] = got;
  }
  if (context.mounted) await askAi(context, ai, promptFor(store, j, text));
}

/// One button per assistant chosen in Settings, side by side.
class AiButtons extends StatelessWidget {
  const AiButtons({super.key, required this.store, required this.onAsk, this.filled = false});
  final Store store;
  final void Function(Ai)? onAsk;
  final bool filled;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, ai) in Ai.chosen(store).indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
              child: filled
                  ? FilledButton(onPressed: onAsk == null ? null : () => onAsk!(ai), child: Text('Ask ${ai.label}'))
                  : OutlinedButton(onPressed: onAsk == null ? null : () => onAsk!(ai), child: Text('Ask ${ai.label}'))),
        ],
      ]);
}
