import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/programme_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/gate3_user_message_bus.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import '../widgets/programme_pdf_export.dart';
import 'lifestyle_programme_progress_page.dart';

/// R-159 / R-160 / R-168: ONE programme opened. The TOP box holds the progress chart, the PDF export, the talk with Sedi and the programme menu (rename, delete,
/// edit with Sedi); under it ONLY today's steps with their explanations (how to, substitutes, the foods before / after, done / not done + reason); the past days
/// are small boxes that are only ticked or not ticked. The exported file carries the whole record (the backend builds it).
/// «Done» / «not done + reason» / feedback go to the ledger and I7 that chat and the smart notifications read, so the whole app knows what happened.
class LifestyleProgrammeDetailPage extends StatefulWidget {
  final String programmeId;
  final String title;
  final LifestyleEnergyService? service;

  /// The calendar day the page treats as «today» (tests pin it; the app uses the phone's clock).
  final DateTime? today;

  const LifestyleProgrammeDetailPage({super.key, required this.programmeId, required this.title, this.service, this.today});

  @override
  State<LifestyleProgrammeDetailPage> createState() => _LifestyleProgrammeDetailPageState();
}

class _PastDay {
  final String day;
  final bool done;
  const _PastDay(this.day, this.done);
}

class _LifestyleProgrammeDetailPageState extends State<LifestyleProgrammeDetailPage> {
  static const _ratings = ['easy', 'ok', 'hard', 'unsuitable', 'pain'];
  static const _reasons = ['no_time', 'tired', 'pain', 'too_hard', 'other'];
  late final LifestyleEnergyService _service = widget.service ?? LifestyleEnergyService();
  ProgrammeCard? _card;
  List<ProgrammeCard> _siblings = const []; // R-162: the other programmes of the same merged plan (e.g. the meals next to the training)
  ProgrammeNutrition? _nutrition;
  bool _loading = true;
  bool _busy = false;
  String? _titleOverride; // R-168: the new name right after a rename (before the next reload)
  final Map<String, String> _rated = {}; // programme id -> the rating chosen on this page

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);
  DateTime get _now => widget.today ?? DateTime.now();
  String get _title => _titleOverride ?? _card?.title ?? widget.title;

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      _service.fetchProgrammes(),
      _service.fetchProgrammeNutrition(widget.programmeId),
    ]);
    if (!mounted) return;
    final list = (results[0] as dynamic).data as ProgrammeList?;
    final nutrition = (results[1] as dynamic).data as ProgrammeNutrition?;
    ProgrammeCard? found;
    for (final p in list?.programmes ?? const <ProgrammeCard>[]) {
      if (p.id == widget.programmeId) found = p;
    }
    final group = found?.group ?? '';
    final siblings = group.isEmpty
        ? const <ProgrammeCard>[]
        : [for (final p in list?.programmes ?? const <ProgrammeCard>[]) if (p.group == group && p.id != widget.programmeId) p];
    setState(() {
      _card = found ?? _card;
      if (found != null) {
        _siblings = siblings;
        _titleOverride = null;
      }
      _nutrition = nutrition ?? _nutrition;
      _loading = false;
    });
  }

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  void _toChat(String message) {
    Gate3UserMessageBus.instance.publish(message);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _done(String pid, ProgrammeItem item) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await _service.markProgrammeDone(pid, item.key);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(r.ok ? _t('programme.done.saved') : _t('programme.done.failed'));
    if (r.ok) await _load();
  }

  Future<void> _notDone(String pid, ProgrammeItem item) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true, // R-159 Codex P2: a short (landscape) screen scrolls the five reasons instead of hiding the lower ones
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_t('programme.notdone.title'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
              const SizedBox(height: 12),
              for (final r in _reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SediCapsuleButton(label: _t('programme.skipopt.$r'), height: 40, onTap: () => Navigator.of(ctx).pop(r)),
                ),
            ],
          ),
          ),
        ),
      ),
    );
    if (reason == null || !mounted || _busy) return;
    setState(() => _busy = true);
    final r = await _service.skipProgramme(pid, item.key, reason);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(r.ok ? _t('programme.done.saved') : _t('programme.done.failed'));
    if (r.ok) await _load();
  }

  Future<void> _feedback(String pid, String rating) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _rated[pid] = rating;
    });
    final r = await _service.sendProgrammeFeedback(pid, rating);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(r.ok ? _t('programme.done.saved') : _t('programme.done.failed'));
    if (r.ok) await _load();
  }

  // ------------------------------------------------------------------ R-168: the programme menu (rename / delete / edit with Sedi)

  Future<void> _menu(ProgrammeCard p, String action) async {
    if (action == 'edit') {
      _toChat(_t('programme.edit.seed').replaceAll('{title}', p.title));
    } else if (action == 'rename') {
      await _rename(p);
    } else if (action == 'delete') {
      await _delete(p);
    }
  }

  Future<void> _rename(ProgrammeCard p) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(
        initial: p.title,
        title: _t('programme.rename.title'),
        saveLabel: _t('programme.rename.save'),
        cancelLabel: _t('programme.rename.cancel'),
      ),
    );
    if (name == null || name.trim().isEmpty || name.trim() == p.title || !mounted || _busy) return;
    setState(() => _busy = true);
    final r = await _service.renameProgramme(p.id, name.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      setState(() => _titleOverride = name.trim());
      _snack(_t('programme.done.saved'));
      await _load();
    } else {
      _snack(_t('programme.rename.failed'));
    }
  }

  Future<void> _delete(ProgrammeCard p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('programme.delete.title')),
        content: Text(_t('programme.delete.body')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(_t('programme.rename.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(_t('programme.delete.confirm'))),
        ],
      ),
    );
    if (sure != true || !mounted || _busy) return;
    setState(() => _busy = true);
    final r = await _service.deleteProgramme(p.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      _snack(_t('programme.delete.done'));
      Navigator.of(context).pop(true); // the list behind reloads (it awaits this page)
    } else {
      _snack(_t('programme.delete.failed'));
    }
  }

  // ------------------------------------------------------------------ build

  /// The steps planned for today's weekday (a step without weekdays is planned every day).
  List<ProgrammeItem> _todayItems(ProgrammeCard p) => [for (final it in p.items) if (it.days.isEmpty || it.days.contains(_now.weekday)) it];

  /// R-168: every past day of the plan (the logs the backend sends, today excluded) as ticked / not ticked - newest first.
  List<_PastDay> _pastDays(List<ProgrammeCard> cards) {
    final today = _iso(_now);
    final byDay = <String, List<String>>{};
    for (final c in cards) {
      for (final it in c.items) {
        for (final e in it.log) {
          if (e.day == today || e.state == 'today' || e.day.compareTo(today) > 0) continue;
          byDay.putIfAbsent(e.day, () => []).add(e.state);
        }
      }
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final d in days) _PastDay(d, byDay[d]!.every((s) => s == 'done'))];
  }

  @override
  Widget build(BuildContext context) {
    final p = _card;
    return SediSoftPage(
      title: _title,
      onRefresh: _load,
      children: [
        if (_loading && p == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (p == null)
          SediSoftCard(child: Text(_t('exercise.list.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else ...[
          _topBox(p),
          const SizedBox(height: 14),
          ..._todayPart(p),
          if (_nutrition != null && p.domain != 'nutrition') _nutritionBox(p, _nutrition!),
          // R-162: a merged plan shows its other part (meals beside the training) in the same page - today's steps of it, with the same ticks.
          for (final s in _siblings) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
              child: Text(s.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
            ),
            ..._itemsOf(s),
            _footer(s, full: false), // Codex P2: the folded programme keeps its own chart and feedback
            const SizedBox(height: 10),
          ],
          _pastPart([p, ..._siblings]),
          const SizedBox(height: 10),
          _footer(p),
        ],
      ],
    );
  }

  /// R-168: the TOP box - the name, the week / month percent, the programme menu, the chart, the export and the talk with Sedi.
  Widget _topBox(ProgrammeCard p) {
    final parts = <String>[
      if (p.week.percent != null) _t('programme.week').replaceAll('{n}', _d('${p.week.percent}')),
      if (p.month.percent != null) _t('programme.month').replaceAll('{n}', _d('${p.month.percent}')),
      if (!p.active) _t('programme.paused'),
    ];
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: parts.isEmpty
                    ? const SizedBox.shrink()
                    : Text(parts.join(' · '), style: const TextStyle(fontSize: 12, color: SediSoft.muted)),
              ),
              PopupMenuButton<String>(
                tooltip: _t('programme.menu.tooltip'),
                icon: const Icon(Icons.more_horiz_rounded, color: SediGlass.inkDeep),
                onSelected: (a) => _menu(p, a),
                itemBuilder: (_) => [
                  PopupMenuItem<String>(value: 'rename', child: Text(_t('programme.menu.rename'))),
                  PopupMenuItem<String>(value: 'edit', child: Text(_t('programme.menu.edit'))),
                  PopupMenuItem<String>(value: 'delete', child: Text(_t('programme.menu.delete'))),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          SediCapsuleButton(
            label: _t('programme.chart'),
            primary: true,
            height: 38,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => LifestyleProgrammeProgressPage(programmeId: p.id, title: p.title, service: _service),
            )),
          ),
          const SizedBox(height: 8),
          // The file itself is the PDF the backend makes (R-148: GET /status-report/pdf?programme_id=) with the WHOLE record (R-168) and the user shares.
          SediCapsuleButton(label: _t('programme.export'), height: 38, onTap: () => ProgrammePdfExport.run(context, p.id)),
          const SizedBox(height: 8),
          SediCapsuleButton(label: _t('programme.talk'), height: 38, onTap: () => _toChat(_t('programme.seed').replaceAll('{title}', p.title))),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
        child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
      );

  /// Today's part: the title, the programme's own explanation (Sedi's note) and ONLY today's steps.
  List<Widget> _todayPart(ProgrammeCard p) {
    return [
      _sectionTitle(_t('programme.today.title')),
      if (p.note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SediSoftCard(child: Text(p.note, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12, height: 1.8, color: SediGlass.ink))),
        ),
      ..._itemsOf(p),
    ];
  }

  List<Widget> _itemsOf(ProgrammeCard p) {
    final today = _todayItems(p);
    if (today.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SediSoftCard(child: Text(_t('programme.today.none'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted))),
        ),
      ];
    }
    return [for (final it in today) Padding(padding: const EdgeInsets.only(bottom: 10), child: _itemBox(p, it))];
  }

  /// R-168: the past days - small boxes, only ticked or not ticked (the day's weekday above, the full date as the tooltip).
  Widget _pastPart(List<ProgrammeCard> cards) {
    final days = _pastDays(cards);
    if (days.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        _sectionTitle(_t('programme.past.title')),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final d in days) _pastBox(d)]),
      ],
    );
  }

  Widget _pastBox(_PastDay d) {
    final weekday = DateTime.tryParse(d.day)?.weekday;
    final date = _d(CalendarDateMath.formatIsoForLanguage(d.day, _lang));
    final state = _t(d.done ? 'programme.past.done' : 'programme.past.notdone');
    return Tooltip(
      message: '$date · $state',
      child: Semantics(
        label: '$date, $state',
        child: Container(
          key: ValueKey('past-${d.day}-${d.done ? 'done' : 'notdone'}'),
          width: 46,
          height: 54,
          decoration: BoxDecoration(
            color: d.done ? const Color(0xFFD7E3A4) : const Color(0xFFF3DEC4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: d.done ? const Color(0xFF48551F) : const Color(0xFFC9A47A)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(weekday == null ? '' : _t('programme.day.$weekday'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
              const SizedBox(height: 4),
              Icon(d.done ? Icons.check_rounded : Icons.close_rounded, size: 20, color: d.done ? const Color(0xFF48551F) : const Color(0xFF8A5A2B)),
            ],
          ),
        ),
      ),
    );
  }

  /// R-163: «۱.۵ پرس تخم مرغ و پنیر · ≈ ۲۱۰ کالری» - the portion, the food and its energy.
  String _substituteLine(MealSubstitute alt) {
    final qty = alt.qty == alt.qty.roundToDouble() ? alt.qty.toInt().toString() : alt.qty.toStringAsFixed(1);
    final kcal = alt.kcal > 0 ? ' · ${_t('programme.kcal').replaceAll('{n}', _d('${alt.kcal}'))}' : '';
    return '• ${_d(qty)} ${alt.unitLabel} ${alt.name}$kcal';
  }

  /// Codex P2 (PR 59): today's answer keeps its reason - «not done today · you were tired» - the only place the reason is shown now that the word chips are gone.
  String _todayAnswer(ProgrammeItem it, String state) {
    if (state == 'done') return _t('programme.today.done');
    final iso = _iso(_now);
    var reason = '';
    for (final e in it.log) {
      if (e.day == iso && e.state == 'skipped') reason = e.reason;
    }
    final base = _t('programme.today.skipped');
    return reason.isEmpty ? base : '$base · ${_t('programme.skipreason.$reason')}';
  }

  Widget _itemBox(ProgrammeCard p, ProgrammeItem it) {
    final detail = <String>[
      if (it.time.isNotEmpty) _d(it.time),
      if (it.minutes > 0) _t('exercise.minutes').replaceAll('{n}', _d('${it.minutes}')),
      if (it.kcal > 0) _t('programme.kcal').replaceAll('{n}', _d('${it.kcal}')),
    ].join(' · ');
    final today = it.stateOn(_now);
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(it.name.isEmpty ? p.title : it.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
          if (detail.isNotEmpty) Text(detail, style: const TextStyle(fontSize: 11.5, color: SediSoft.muted)),
          if (it.how.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_t('programme.how.title'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SediGlass.ink)),
            const SizedBox(height: 2),
            Text(it.how, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12, height: 1.8, color: SediGlass.ink)),
          ],
          if (it.alternatives.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_t('programme.alt.title'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SediGlass.ink)),
            const SizedBox(height: 2),
            for (final alt in it.alternatives)
              Text(_substituteLine(alt), textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12, height: 1.8, color: SediGlass.ink)),
          ],
          if (p.active) ...[
            const SizedBox(height: 10),
            if (today == 'open')
              Row(
                children: [
                  Expanded(child: SediCapsuleButton(label: _t('programme.done'), height: 36, primary: true, onTap: _busy ? null : () => _done(p.id, it))),
                  const SizedBox(width: 8),
                  Expanded(child: SediCapsuleButton(label: _t('programme.notdone'), height: 36, onTap: _busy ? null : () => _notDone(p.id, it))),
                ],
              )
            else
              Text(_todayAnswer(it, today),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          ],
        ],
      ),
    );
  }

  Widget _foods(NutritionPart part, String titleKey) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${_t(titleKey)} · ${_t('programme.nutrition.kcal').replaceAll('{n}', _d('${part.kcal}'))}',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
        if (part.tip.isNotEmpty) Text(part.tip, style: const TextStyle(fontSize: 11.5, height: 1.7, color: SediSoft.muted)),
        const SizedBox(height: 4),
        for (final f in part.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('• ${_d('${f.qty == f.qty.roundToDouble() ? f.qty.round() : f.qty}')} ${f.unit} ${f.name} (${_t('programme.nutrition.kcal').replaceAll('{n}', _d('${f.kcal}'))})',
                style: const TextStyle(fontSize: 12.5, height: 1.7, color: SediGlass.ink)),
          ),
      ],
    );
  }

  Widget _nutritionBox(ProgrammeCard p, ProgrammeNutrition n) {
    if (n.status == 'ask_allergy' && n.message.isNotEmpty) {
      return SediSoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_t('programme.nutrition.title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
            const SizedBox(height: 6),
            Text(n.message, style: const TextStyle(fontSize: 12.5, height: 1.8, color: SediGlass.ink)),
            const SizedBox(height: 10),
            SediCapsuleButton(label: _t('programme.nutrition.talk'), height: 38, onTap: () => _toChat(_t('programme.nutrition.seed').replaceAll('{title}', p.title))),
          ],
        ),
      );
    }
    if (!n.hasFoods) return const SizedBox.shrink();
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_t('programme.nutrition.title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
          const SizedBox(height: 8),
          if (n.before != null) _foods(n.before!, 'programme.nutrition.before'),
          if (n.before != null && n.after != null) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1, color: Color(0x8CB4BC8A))),
          if (n.after != null) _foods(n.after!, 'programme.nutrition.after'),
          const SizedBox(height: 10),
          SediCapsuleButton(label: _t('programme.nutrition.talk'), height: 38, onTap: () => _toChat(_t('programme.nutrition.seed').replaceAll('{title}', p.title))),
        ],
      ),
    );
  }

  Widget _chip(String text, {bool selected = false, VoidCallback? onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _busy ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFD7E3A4) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF48551F)),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: SediGlass.inkDeep)),
      ),
    );
  }

  /// The feedback on the programme (and, for a folded part of a merged plan, its own chart - the main programme's chart / export / talk sit in the top box).
  Widget _footer(ProgrammeCard p, {bool full = true}) {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_t('programme.feedback.title'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final r in _ratings) _chip(_t('programme.rating.$r'), selected: (_rated[p.id] ?? p.lastRating) == r, onTap: () => _feedback(p.id, r))],
          ),
          if (!full) ...[
            const SizedBox(height: 12),
            SediCapsuleButton(
              label: _t('programme.chart'),
              primary: true,
              height: 38,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => LifestyleProgrammeProgressPage(programmeId: p.id, title: p.title, service: _service),
              )),
            ),
          ],
        ],
      ),
    );
  }
}

/// R-168: the rename dialog owns its text controller (disposed with the dialog, never while it animates out).
class _RenameDialog extends StatefulWidget {
  final String initial;
  final String title;
  final String saveLabel;
  final String cancelLabel;

  const _RenameDialog({required this.initial, required this.title, required this.saveLabel, required this.cancelLabel});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(controller: _c, autofocus: true, maxLength: 60, textInputAction: TextInputAction.done, onSubmitted: (v) => Navigator.of(context).pop(v)),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(widget.cancelLabel)),
        TextButton(onPressed: () => Navigator.of(context).pop(_c.text), child: Text(widget.saveLabel)),
      ],
    );
  }
}
