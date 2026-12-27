import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'job_card.dart';
import 'store.dart';
import 'theme.dart';

class QueuePage extends StatelessWidget {
  const QueuePage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final q = store.queue;
    return Page640(maxWidth: listWidth, children: [
      Text('Queue', style: context.t.headlineMedium),
      const SizedBox(height: 6),
      Text('Roles you saved, your cities first, then closing soonest.', style: context.t.bodySmall),
      const SizedBox(height: 16),
      if (q.isEmpty)
        Padding(padding: const EdgeInsets.only(top: 60), child: Text('Swipe a role right, or tap its bookmark, to line it up here. Then apply to all of them in one go.', textAlign: TextAlign.center, style: context.t.bodySmall))
      else
        Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: () => applyQueue(context, store), child: Text('Apply to ${q.length == 1 ? 'it' : 'all ${q.length}, one by one'}'))),
      const SizedBox(height: 16),
      JobGrid(store: store, jobs: q),
    ]);
  }
}

class AppliedPage extends StatefulWidget {
  const AppliedPage({super.key, required this.store});
  final Store store;
  @override
  State<AppliedPage> createState() => _AppliedPageState();
}

class _AppliedPageState extends State<AppliedPage> {
  String _f = 'all';
  Store get s => widget.store;
  String _stage(Json m) => '${m['stage'] ?? 'applied'}';
  static const _colors = {'applied': C.accent, 'interview': C.amber, 'offer': C.mint, 'rejected': C.dim};

  Future<void> _note(String id, Json m) async {
    final c = TextEditingController(text: '${m['note'] ?? ''}');
    final v = await showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
              backgroundColor: C.card,
              title: Text('Note', style: context.t.titleLarge),
              content: TextField(controller: c, autofocus: true, minLines: 3, maxLines: 6, decoration: const InputDecoration(fillColor: C.raised, hintText: 'Interview date, contact, next step')),
              actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save'))],
            ));
    if (v != null) s.setNote(id, v);
  }

  @override
  Widget build(BuildContext context) {
    final all = s.applications;
    final list = [
      for (final e in all)
        if (_f == 'all' || (_f == 'follow' ? Store.needsFollowUp(e.value) : _stage(e.value) == _f)) e,
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: listWidth),
        child: LayoutBuilder(builder: (context, box) {
          final cols = cardColumns(box.maxWidth), lines = CardRow.rows(list, cols);
          return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 130),
          itemCount: lines.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Applied', style: context.t.headlineMedium),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (id, label) in [('all', 'All'), ('follow', 'Follow up'), for (final e in stages.entries) (e.key, e.value == 'Applied' ? 'Waiting' : e.value)])
                    ChoiceChip(
                        label: Text('$label ${all.where((e) => id == 'all' || (id == 'follow' ? Store.needsFollowUp(e.value) : _stage(e.value) == id)).length}'), selected: _f == id, onSelected: (_) => setState(() => _f = id)),
                ]),
                const SizedBox(height: 16),
                if (list.isEmpty) Padding(padding: const EdgeInsets.only(top: 48), child: Center(child: Text(all.isEmpty ? 'Applications you send show up here, with their progress.' : 'None at this stage.', style: context.t.bodySmall))),
              ]);
            }
            return CardRow(columns: cols, children: [for (final e in lines[i - 1]) _card(e)]);
          },
          );
        }),
      ),
    );
  }

  Widget _card(MapEntry<String, Json> e) {
            final m = e.value, at = Store.appliedAt(m), stage = _stage(m), note = '${m['note'] ?? ''}';
            final url = Uri.tryParse('${(m['job'] as Map?)?['apply_url'] ?? ''}');
            return Panel(
                padding: const EdgeInsets.fromLTRB(20, 18, 8, 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m['title'] ?? 'Role'}', style: context.t.titleMedium),
                      Text('${m['company'] ?? ''}'),
                      if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note, style: context.t.bodySmall)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        Tag(stages[stage] ?? stage, color: _colors[stage] ?? C.dim),
                        if (at != null) Tag(fmtDate(at)),
                        if (Store.needsFollowUp(m)) const Tag('Follow up', color: C.mint),
                      ]),
                    ]),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Update',
                    color: C.raised,
                    icon: const Icon(Icons.more_vert_rounded, color: C.dim),
                    onSelected: (v) => switch (v) {
                      'note' => _note(e.key, m),
                      'open' => launchUrl(url!, mode: LaunchMode.externalApplication),
                      'undo' => s.unapply(e.key),
                      'copy' => copy(context, 'Follow-up message',
                          'Hello,\n\nI applied for the ${m['title']} role at ${m['company']}${at == null ? '' : ' on ${fmtDate(at)}'} and wanted to check whether there is any update. I’m still very interested and happy to share anything else you need.\n\nRegards,\n${s.pf('name')}'),
                      _ => s.setStage(e.key, v),
                    },
                    itemBuilder: (_) => [
                      for (final x in stages.entries) if (x.key != stage) PopupMenuItem(value: x.key, child: Text('Move to ${x.value}')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'copy', child: Text('Copy follow-up message')),
                      const PopupMenuItem(value: 'note', child: Text('Edit note')),
                      if (url != null && url.hasScheme) const PopupMenuItem(value: 'open', child: Text('Open listing')),
                      const PopupMenuItem(value: 'undo', child: Text('I didn’t apply')),
                    ],
                  ),
                ]),
              );
  }
}
