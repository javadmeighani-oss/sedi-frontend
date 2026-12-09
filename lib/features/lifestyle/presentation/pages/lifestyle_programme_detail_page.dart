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

/// R-159 / R-160: ONE exercise programme opened - every move with its weekdays, time, minutes and kcal, whether it was done or not (with the reason) on each
/// planned day of the week, the foods Sedi suggests BEFORE and AFTER the session, the feedback, talk-to-Sedi, the progress chart and the export.
/// «Done» / «not done + reason» / feedback go to the ledger and I7 that chat and the smart notifications read, so the whole app knows what happened.
class LifestyleProgrammeDetailPage extends StatefulWidget {
  final String programmeId;
  final String title;
  final LifestyleEnergyService? service;

  const LifestyleProgrammeDetailPage({super.key, required this.programmeId, required this.title, this.service});

  @override
  State<LifestyleProgrammeDetailPage> createState() => _LifestyleProgrammeDetailPageState();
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
  final Map<String, String> _rated = {}; // programme id -> the rating chosen on this page

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);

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
      if (found != null) _siblings = siblings;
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

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final p = _card;
    return SediSoftPage(
      title: widget.title,
      onRefresh: _load,
      children: [
        if (_loading && p == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (p == null)
          SediSoftCard(child: Text(_t('exercise.list.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else ...[
          _header(p),
          const SizedBox(height: 10),
          for (final it in p.items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _itemBox(p, it)),
          if (_nutrition != null && p.domain != 'nutrition') _nutritionBox(p, _nutrition!),
          // R-162: a merged plan shows its other part (meals beside the training) in the same page, with the same done / not-done ticks.
          for (final s in _siblings) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
              child: Text(s.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
            ),
            for (final it in s.items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _itemBox(s, it)),
            _footer(s, full: false), // Codex P2: the folded programme keeps its own chart and feedback
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 10),
          _footer(p),
        ],
      ],
    );
  }

  Widget _header(ProgrammeCard p) {
    final parts = <String>[
      if (p.week.percent != null) _t('programme.week').replaceAll('{n}', _d('${p.week.percent}')),
      if (p.month.percent != null) _t('programme.month').replaceAll('{n}', _d('${p.month.percent}')),
      if (!p.active) _t('programme.paused'),
    ];
    if (parts.isEmpty && p.note.isEmpty) return const SizedBox.shrink();
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (parts.isNotEmpty) Text(parts.join(' · '), style: const TextStyle(fontSize: 12, color: SediSoft.muted)),
          if (p.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(p.note, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12, height: 1.8, color: SediGlass.ink)),
          ],
        ],
      ),
    );
  }

  /// Weekday letters in the week order of the language (Saturday first in fa / ar), the planned ones filled.
  Widget _weekdays(ProgrammeItem it) {
    final order = _lang == 'en' ? const [1, 2, 3, 4, 5, 6, 7] : const [6, 7, 1, 2, 3, 4, 5];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final d in order)
          Container(
            width: 34,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: it.days.contains(d) ? const Color(0xFFD7E3A4) : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: it.days.contains(d) ? const Color(0xFF48551F) : const Color(0x8CB4BC8A)),
            ),
            child: Text(_t('programme.day.$d'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: it.days.contains(d) ? SediGlass.inkDeep : SediSoft.muted)),
          ),
      ],
    );
  }

  Widget _logChip(ProgrammeLogEntry e) {
    final String text;
    final Color bg;
    switch (e.state) {
      case 'done':
        text = _t('programme.log.done');
        bg = const Color(0xFFD7E3A4);
        break;
      case 'skipped':
        text = '${_t('programme.notdone')}: ${_t('programme.skipreason.${e.reason.isEmpty ? 'other' : e.reason}')}';
        bg = const Color(0xFFF3DEC4);
        break;
      case 'today':
        text = _t('programme.log.today');
        bg = const Color(0xFFEFF2E2);
        break;
      default:
        text = _t('programme.log.missed');
        bg = const Color(0xFFEDEDED);
    }
    final date = CalendarDateMath.formatIsoForLanguage(e.day, _lang);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text('${_d(date)} · $text', style: const TextStyle(fontSize: 11, color: SediGlass.ink)),
    );
  }

  /// R-163: «۱.۵ پرس تخم مرغ و پنیر · ≈ ۲۱۰ کالری» - the portion, the food and its energy.
  String _substituteLine(MealSubstitute alt) {
    final qty = alt.qty == alt.qty.roundToDouble() ? alt.qty.toInt().toString() : alt.qty.toStringAsFixed(1);
    final kcal = alt.kcal > 0 ? ' · ${_t('programme.kcal').replaceAll('{n}', _d('${alt.kcal}'))}' : '';
    return '• ${_d(qty)} ${alt.unitLabel} ${alt.name}$kcal';
  }

  Widget _itemBox(ProgrammeCard p, ProgrammeItem it) {
    final detail = <String>[
      if (it.time.isNotEmpty) _d(it.time),
      if (it.minutes > 0) _t('exercise.minutes').replaceAll('{n}', _d('${it.minutes}')),
      if (it.kcal > 0) _t('programme.kcal').replaceAll('{n}', _d('${it.kcal}')),
    ].join(' · ');
    final today = it.stateOn();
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
          if (it.days.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_t('programme.days.title'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SediGlass.ink)),
            const SizedBox(height: 4),
            _weekdays(it),
          ],
          const SizedBox(height: 10),
          Text(_t('programme.log.title'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: SediGlass.ink)),
          const SizedBox(height: 4),
          if (it.log.isEmpty)
            Text(_t('programme.log.empty'), style: const TextStyle(fontSize: 11.5, color: SediSoft.muted))
          else
            Wrap(spacing: 6, runSpacing: 6, children: [for (final e in it.log) _logChip(e)]),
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
              Text(_t(today == 'done' ? 'programme.today.done' : 'programme.today.skipped'),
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
          const SizedBox(height: 12),
          if (full) ...[
            SediCapsuleButton(
              label: _t('programme.talk'),
              height: 38,
              onTap: () => _toChat(_t('programme.seed').replaceAll('{title}', p.title)),
            ),
            const SizedBox(height: 8),
          ],
          SediCapsuleButton(
            label: _t('programme.chart'),
            primary: true,
            height: 38,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => LifestyleProgrammeProgressPage(programmeId: p.id, title: p.title, service: _service),
            )),
          ),
          const SizedBox(height: 8),
          // The export sits in this box (R-159); the file itself is the PDF the backend makes (R-148: GET /status-report/pdf?programme_id=) and the user shares.
          if (full) ...[
            const SizedBox(height: 8),
            SediCapsuleButton(label: _t('programme.export'), height: 38, onTap: () => ProgrammePdfExport.run(context, p.id)),
          ],
        ],
      ),
    );
  }
}
