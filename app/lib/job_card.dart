import 'package:material_ui/material_ui.dart';

import 'apply.dart';
import 'ask_ai.dart';
import 'rules.dart';
import 'store.dart';
import 'tailor_page.dart';
import 'theme.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String fmtDate(DateTime d) => '${d.day} ${_mon[d.month - 1]}';
String plural(int n, String w) => '$n $w${n == 1 ? '' : 's'}';
String cut(String s, int n) => s.length > n ? '${s.substring(0, n - 1).trimRight()}…' : s;

String dueText(Job j) {
  final d = j.daysLeft!;
  return d < 0 ? 'Closed ${fmtDate(j.deadline!)}' : d == 0 ? 'Last day' : d <= 3 ? '${plural(d, 'day')} left' : 'By ${fmtDate(j.deadline!)}';
}

class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.store, required this.job});
  final Store store;
  final Job job;

  void _delete(BuildContext context) => toast(context, 'Deleted “${job.title}”', store.mark(job, {'deleted': true, 'saved': false}));

  @override
  Widget build(BuildContext context) {
    final view = store.viewOf(job), saved = store.saved(job);
    final card = Panel(
      onTap: () => showJob(context, store, job),
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(job.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.t.titleMedium),
            const SizedBox(height: 4),
            Text(job.company.isEmpty ? 'Company not listed' : job.company, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.bodyMedium),
            const SizedBox(height: 3),
            Row(children: [
              const Icon(Icons.place_outlined, size: 13, color: C.dim),
              const SizedBox(width: 4),
              Expanded(child: Text(job.location, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.bodySmall?.copyWith(fontSize: 12))),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (job.salary != null) Tag(cut(job.pay, 28), color: C.mint),
              if (job.deadline != null) Tag(dueText(job), color: job.closingSoon ? C.amber : C.dim),
              if (job.isNew) const Tag('New', color: C.accent),
              Tag(job.category == 'Other' ? 'Not a tech role' : job.category),
              if (job.jobType.isNotEmpty) Tag(cut(job.jobType, 26)),
              if (job.experience.isNotEmpty) Tag(cut(job.experience, 32)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          if (view == 'open') ...[
            FilledButton(onPressed: () => applyTo(context, store, job), child: Text(job.url == null && job.applyEmail.isNotEmpty ? 'Email CV' : 'Apply')),
            const Spacer(),
            IconButton(
                tooltip: saved ? 'Remove from queue' : 'Add to queue',
                onPressed: () => toast(context, saved ? 'Removed from queue' : 'Added to queue', store.mark(job, {'saved': !saved})),
                icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? C.accent : C.dim)),
            IconButton(
                tooltip: 'Mark applied', onPressed: () => toast(context, 'Marked “${job.title}” as applied', store.mark(job, {'applied': true})), icon: const Icon(Icons.check_rounded, color: C.dim)),
            IconButton(tooltip: 'Delete', onPressed: () => _delete(context), icon: const Icon(Icons.delete_outline_rounded, color: C.dim)),
          ] else
            OutlinedButton(
                onPressed: () => toast(context, 'Back in open roles', store.mark(job, view == 'deleted' ? {'deleted': false} : {'applied': false})),
                child: Text(view == 'deleted' ? 'Restore' : 'Not applied')),
        ]),
      ]),
    );
    if (view != 'open') return card;
    Widget back(Alignment a, IconData i, Color c) => Container(
        alignment: a, padding: const EdgeInsets.symmetric(horizontal: 28), decoration: BoxDecoration(color: c.withValues(alpha: .16), borderRadius: BorderRadius.circular(rCard)), child: Icon(i, color: c));
    return Dismissible(
      key: ValueKey(job.key),
      background: back(Alignment.centerLeft, Icons.bookmark_rounded, C.accent),
      secondaryBackground: back(Alignment.centerRight, Icons.delete_outline_rounded, C.coral),
      confirmDismiss: (d) async {
        if (d == DismissDirection.startToEnd) {
          if (!saved) toast(context, 'Added to queue', store.mark(job, {'saved': true}));
          return false;
        }
        return true;
      },
      onDismissed: (_) => _delete(context),
      child: card,
    );
  }
}

void showJob(BuildContext context, Store store, Job j) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .85),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
           Flexible(
            child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(j.title, style: context.t.headlineSmall),
              const SizedBox(height: 8),
              Text(j.company, style: context.t.titleMedium),
              Text(j.location, style: context.t.bodySmall),
              const SizedBox(height: 16),
              for (final (k, v) in [
                ('Pay', j.salary != null ? j.pay : 'Not listed'),
                ('Apply by', j.deadline == null ? 'No deadline given' : fmtDate(j.deadline!)),
                ('Experience', j.experience.isEmpty ? 'Not stated' : j.experience),
                ('Field', j.category),
                ('Found on', '${j.source}${j.posted == null ? '' : ', posted ${fmtDate(j.posted!)}'}'),
              ])
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 104, child: Text(k, style: context.t.bodySmall)), Expanded(child: Text(v))])),
              if (j.details.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: SelectableText(j.details, style: context.t.bodyMedium)),
            ]),
           )),
           Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              OutlinedButton(
                  onPressed: () {
                    Navigator.pop(sheet);
                    openTailor(context, store, j);
                  },
                  child: const Text('Prepare application')),
              const SizedBox(height: 10),
              AiButtons(store: store, onAsk: (ai) {
                Navigator.pop(sheet);
                askAboutJob(context, store, j, ai);
              }),
              const SizedBox(height: 10),
              if (store.viewOf(j) == 'open')
                FilledButton(
                    onPressed: () {
                      Navigator.pop(sheet);
                      applyTo(context, store, j);
                    },
                    child: Text(j.url == null && j.applyEmail.isNotEmpty ? 'Email CV' : opensInApp(j) ? 'Apply with autofill' : 'Apply on ${j.url?.host.replaceFirst('www.', '') ?? 'site'}')),
            ]),
           ),
          ]),
        ),
      ),
    );

/// Job cards in as many columns as fit.
class JobGrid extends StatelessWidget {
  const JobGrid({super.key, required this.store, required this.jobs});
  final Store store;
  final List<Job> jobs;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = cardColumns(box.maxWidth);
        return Column(children: [
          for (final r in CardRow.rows(jobs, cols)) CardRow(key: ValueKey(r.first.key), columns: cols, children: [for (final j in r) JobCard(key: ValueKey(j.key), store: store, job: j)]),
        ]);
      });
}
