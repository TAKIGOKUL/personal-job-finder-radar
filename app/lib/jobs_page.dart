import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'job_card.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';

class JobsPage extends StatefulWidget {
  const JobsPage({super.key, required this.store, required this.tab, required this.onTab});
  final Store store;
  final String tab;
  final ValueChanged<String> onTab;
  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _q = TextEditingController();
  String _view = 'open';
  Store get s => widget.store;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  /// Headings (String, String note) and jobs, in the website's groups.
  List<Object> _rows(List<Job> all) {
    final tab = widget.tab, sort = s.sort, out = <Object>[];
    void group(String title, String note, List<Job> jobs, {bool always = false}) {
      if (jobs.isEmpty && !always) return;
      out.add((title, jobs.length, note));
      out.addAll(jobs);
    }

    final closing = _view == 'open' && tab != 'elapsed' ? s.sorted(all.where((j) => j.closingSoon), 'deadline') : <Job>[];
    final list = all.where((j) => !closing.contains(j)).toList();
    group('Closing within 3 days', '', closing);
    switch (tab) {
      case 'referrals':
        final open = list.where((j) => !j.needsExp);
        group('Tech roles for freshers', 'Any pay', open.where((j) => j.category != 'Other').toList());
        group('Other roles for freshers', '', open.where((j) => j.category == 'Other').toList());
        group('Asks for experience', '', list.where((j) => j.needsExp).toList());
      case 'walkin' || 'mnc' || 'germany':
        group(tab == 'mnc' ? 'Fresher openings' : tab == 'walkin' ? 'Walk-in drives' : 'Visa-sponsored roles', '', list);
      default:
        group('Pay listed', '₹25k a month or more', list.where((j) => j.salary != null).toList());
        final unpaid = list.where((j) => j.salary == null);
        group('Pay not listed', '', sort.startsWith('salary') ? s.sorted(unpaid, 'newest') : unpaid.toList());
    }
    return out;
  }

  void _filters() => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ListenableBuilder(
          listenable: s,
          builder: (context, _) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Field', style: context.t.titleMedium),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final c in ['all', ...tech]) ChoiceChip(backgroundColor: C.raised, label: Text(c == 'all' ? 'All fields' : c), selected: s.cat == c, onSelected: (_) => s.cat = c),
                    ]),
                    const SizedBox(height: 20),
                    Text('Sort', style: context.t.titleMedium),
                    Text(s.cities.isEmpty ? 'No city is put first. Choose some in Settings.' : '${s.cities.map(cityLabel).join(', then ')} first. Change this in Settings.', style: context.t.bodySmall),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final e in sorts.entries) ChoiceChip(backgroundColor: C.raised, label: Text(e.value), selected: s.sort == e.key, onSelected: (_) => s.sort = e.key),
                    ]),
                  ]),
                ),
              )));

  Future<void> _addReferrals() async {
    final c = TextEditingController();
    final text = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (sheet) => Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(sheet).bottom),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Add referral posts', style: context.t.headlineSmall),
                const SizedBox(height: 8),
                Text('Copy the posts in Telegram and paste them here. They stay on this device and in your own account.', style: context.t.bodySmall),
                const SizedBox(height: 14),
                TextField(controller: c, minLines: 6, maxLines: 10, decoration: const InputDecoration(fillColor: C.raised, hintText: 'Company - …\nRole - …\nHow to Apply: …')),
                const SizedBox(height: 14),
                FilledButton(onPressed: () => Navigator.pop(sheet, c.text), child: const Text('Add posts')),
              ]),
            ));
    if (text == null || text.trim().isEmpty || !mounted) return;
    final n = s.addReferrals(text);
    toast(context, n == null ? 'No posts found. Each needs a “Company - …” and a “Role - …” line.' : 'Added ${plural(n, 'referral')}.');
  }

  @override
  Widget build(BuildContext context) {
    final info = tabs.firstWhere((t) => t.id == widget.tab);
    final base = s.tab(widget.tab).where((j) => j.matches(_q.text, s.cat)).toList();
    final counts = {'open': 0, 'applied': 0, 'deleted': 0};
    for (final j in base) {
      counts.update(s.viewOf(j), (n) => n + 1);
    }
    final rows = _rows(s.sorted(base.where((j) => s.viewOf(j) == _view), s.sort));
    final filtered = s.cat != 'all' || s.sort != 'salary-desc';
    final empty = _q.text.isNotEmpty || s.cat != 'all'
        ? 'No roles match. Clear the search or pick “All fields”.'
        : widget.tab == 'referrals'
            ? 'No referral posts yet. Add some to list them here.'
            : _view == 'open'
                ? (s.loadError ?? 'No open roles here right now.')
                : 'Roles you mark as $_view collect here.';
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(info.label, style: context.t.headlineMedium)),
        if (widget.tab == 'referrals') FilledButton.icon(onPressed: _addReferrals, icon: const Icon(Icons.add_rounded, size: 20), label: const Text('Add')),
        if (widget.tab == 'mnc')
          OutlinedButton(
              onPressed: () async {
                final name = await Navigator.of(context).push(MaterialPageRoute<String>(builder: (_) => CompaniesPage(store: s)));
                if (name != null) setState(() => _q.text = name);
              },
              child: const Text('Company tracker')),
      ]),
      const SizedBox(height: 6),
      Text(info.lede, style: context.t.bodySmall),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            child: TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    hintText: 'Role, company or skill',
                    prefixIcon: const Icon(Icons.search_rounded, color: C.dim),
                    suffixIcon: _q.text.isEmpty ? null : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded), onPressed: () => setState(_q.clear))))),
        const SizedBox(width: 8),
        IconButton.filled(
            tooltip: 'Filter and sort',
            style: IconButton.styleFrom(backgroundColor: filtered ? C.accent : C.card, foregroundColor: filtered ? C.onAccent : C.ink, minimumSize: const Size(52, 52)),
            onPressed: _filters,
            icon: const Icon(Icons.tune_rounded)),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        for (final v in const [('open', 'Open'), ('applied', 'Applied'), ('deleted', 'Deleted')])
          ChoiceChip(label: Text('${v.$2} ${counts[v.$1]}'), selected: _view == v.$1, onSelected: (_) => setState(() => _view = v.$1)),
      ]),
      if (widget.tab == 'germany')
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Panel(
            onTap: () => launchUrl(Uri.parse('https://www.make-it-in-germany.com/en/visa-residence/types/eu-blue-card'), mode: LaunchMode.externalApplication),
            child: Row(children: [
              Expanded(child: Text('Most of these employers use the EU Blue Card, which has a minimum salary. Check the current amount and German-language needs before you apply.', style: context.t.bodySmall)),
              const SizedBox(width: 12),
              const Icon(Icons.open_in_new_rounded, size: 20, color: C.dim),
            ]),
          ),
        ),
      if (widget.tab == 'referrals' && s.referralCount > 0)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (s.closedReferrals > 0) ...[
              Text('${plural(s.closedReferrals, 'closed post')} hidden', style: context.t.bodySmall),
              OutlinedButton(onPressed: () => toast(context, 'Removed closed posts', s.removeReferrals(closedOnly: true)), child: const Text('Remove closed')),
            ],
            OutlinedButton(onPressed: () => toast(context, 'Removed all referral posts', s.removeReferrals()), child: const Text('Remove all')),
          ]),
        ),
      if (rows.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 48), child: Center(child: s.loading ? const CircularProgressIndicator() : Text(empty, textAlign: TextAlign.center, style: context.t.bodySmall))),
    ]);
    return Column(children: [
      SizedBox(
        height: 60,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), children: [
          for (final t in s.orderedTabs)
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(t.label), selected: t.id == widget.tab, onSelected: (_) => widget.onTab(t.id))),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: s.refresh,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: listWidth),
              child: LayoutBuilder(builder: (context, box) {
                final cols = cardColumns(box.maxWidth), lines = <Object>[];
                for (final r in rows) {
                  final last = lines.lastOrNull;
                  if (r is! Job) {
                    lines.add(r);
                  } else if (last is List<Job> && last.length < cols) {
                    last.add(r);
                  } else {
                    lines.add(<Job>[r]);
                  }
                }
                return ListView.builder(
                  key: PageStorageKey('${widget.tab}/$_view'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 130),
                  itemCount: lines.length + 1,
                  itemBuilder: (context, i) {
                    if (i == 0) return head;
                    final r = lines[i - 1];
                    if (r is List<Job>) return CardRow(key: ValueKey(r.first.key), columns: cols, children: [for (final j in r) JobCard(key: ValueKey(j.key), store: s, job: j)]);
                    final (title, n, note) = r as (String, int, String);
                    return Padding(
                        padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
                        child: Text.rich(TextSpan(text: '$title  ', style: context.t.titleLarge, children: [TextSpan(text: note.isEmpty ? '$n' : '$n · $note', style: context.t.bodySmall)])));
                  },
                );
              }),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// The big-company tracker. Pops with a company name to show its openings.
class CompaniesPage extends StatefulWidget {
  const CompaniesPage({super.key, required this.store});
  final Store store;
  @override
  State<CompaniesPage> createState() => _CompaniesPageState();
}

class _CompaniesPageState extends State<CompaniesPage> {
  String _f = 'all';
  bool _match(Company c, String f) => f == 'all' || (f == 'watch' ? c.status == 'none' || c.status == 'closed' : c.status == f);

  @override
  Widget build(BuildContext context) {
    final n = <String, int>{};
    for (final j in widget.store.tab('mnc')) {
      n.update(j.bigCompany!.name, (v) => v + 1, ifAbsent: () => 1);
    }
    return Scaffold(
      appBar: AppBar(backgroundColor: C.bg, title: Text('Company tracker', style: context.t.titleLarge)),
      body: Page640(children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (id, label) in statusFilters) ChoiceChip(label: Text('$label ${companies.where((c) => _match(c, id)).length}'), selected: _f == id, onSelected: (_) => setState(() => _f = id)),
        ]),
        for (final (g, label) in companyGroups)
          if (companies.any((c) => c.group == g && _match(c, _f))) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 24, 4, 12), child: Text(label, style: context.t.titleLarge)),
            for (final c in companies.where((c) => c.group == g && _match(c, _f)))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(c.name, style: context.t.titleMedium)),
                      Tag(c.statusText, color: c.status == 'open' ? C.mint : c.status == 'rolling' ? C.accent : C.dim),
                    ]),
                    const SizedBox(height: 4),
                    Text(c.program),
                    const SizedBox(height: 4),
                    Text(c.note, style: context.t.bodySmall),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if ((n[c.name] ?? 0) > 0) FilledButton(onPressed: () => Navigator.pop(context, c.name), child: Text('See ${plural(n[c.name]!, 'opening')}')),
                      OutlinedButton(onPressed: () => launchUrl(Uri.parse(c.url), mode: LaunchMode.externalApplication), child: const Text('Careers site')),
                    ]),
                  ]),
                ),
              ),
          ],
      ]),
    );
  }
}
