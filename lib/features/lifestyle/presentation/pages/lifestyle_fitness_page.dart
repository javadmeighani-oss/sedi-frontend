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
import 'lifestyle_programme_detail_page.dart';

/// R-162 (Javad 2026-12-08): the «Fitness» box holds ONE box - «صحبت با صدی» - with a short explanation under it: an independent nutrition programme, light or
/// professional daily exercise, or BOTH merged in one programme; Sedi follows up and runs the execution. Every programme built that way is listed under it
/// (a merged plan is ONE tile) and opens into its calories, progress chart, each day's moves / meals with how to do them and the done / not-done tick that
/// Sedi ticks through chat or notification (or the user ticks here). There is no manual setup: the user talks to Sedi and the programme appears.
class LifestyleFitnessPage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleFitnessPage({super.key, this.service});

  @override
  State<LifestyleFitnessPage> createState() => _LifestyleFitnessPageState();
}

class _LifestyleFitnessPageState extends State<LifestyleFitnessPage> {
  late final LifestyleEnergyService _service = widget.service ?? LifestyleEnergyService();
  List<ProgrammeCard> _programmes = const [];
  bool _loading = true;
  bool _failed = false;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.fetchProgrammes();
    if (!mounted) return;
    setState(() {
      _programmes = r.data?.programmes ?? _programmes;
      _failed = r.data == null && _programmes.isEmpty;
      _loading = false;
    });
  }

  void _toChat(String message) {
    Gate3UserMessageBus.instance.publish(message);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// One entry per plan: the programmes of a merged plan (same group) collapse into ONE tile led by the exercise part.
  List<List<ProgrammeCard>> _plans() {
    final out = <List<ProgrammeCard>>[];
    final byGroup = <String, List<ProgrammeCard>>{};
    for (final p in _programmes) {
      if (p.group.isEmpty) {
        out.add([p]);
        continue;
      }
      final existing = byGroup[p.group];
      if (existing == null) {
        final fresh = [p];
        byGroup[p.group] = fresh;
        out.add(fresh);
      } else {
        existing.add(p);
      }
    }
    for (final plan in out) {
      plan.sort((a, b) => (a.domain == 'exercise' ? 0 : 1).compareTo(b.domain == 'exercise' ? 0 : 1));
    }
    return out;
  }

  Future<void> _open(ProgrammeCard p) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LifestyleProgrammeDetailPage(programmeId: p.id, title: p.title, service: _service),
    ));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final plans = _plans();
    return SediSoftPage(
      title: _t('fitness.title'),
      onRefresh: _load,
      children: [
        _talkBox(),
        const SizedBox(height: 14),
        if (_loading && _programmes.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (_failed)
          SediSoftCard(child: Text(_t('exercise.list.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else if (plans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(_t('fitness.list.empty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Text(_t('fitness.list.title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
          ),
          for (final plan in plans) Padding(padding: const EdgeInsets.only(bottom: 10), child: _tile(plan)),
        ],
      ],
    );
  }

  Widget _talkBox() {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SediCapsuleButton(label: _t('fitness.talk.title'), primary: true, onTap: () => _toChat(_t('fitness.seed'))),
          const SizedBox(height: 10),
          Text(_t('fitness.talk.hint'), textAlign: TextAlign.justify, style: const TextStyle(fontSize: 13, height: 1.9, fontWeight: FontWeight.w600, color: SediGlass.ink)),
        ],
      ),
    );
  }

  Widget _tile(List<ProgrammeCard> plan) {
    final lead = plan.first;
    final merged = plan.length > 1;
    // Codex P2: the combined week percent is done / planned over the whole plan, never an average of the parts' rounded percents.
    final planned = plan.fold<int>(0, (a, p) => a + p.week.planned);
    final doneSum = plan.fold<int>(0, (a, p) => a + p.week.done);
    final int? pct = planned == 0 ? null : (doneSum * 100 / planned).round();
    final sub = <String>[
      if (merged) _t('fitness.tile.merged') else _t(lead.domain == 'nutrition' ? 'fitness.tile.nutrition' : 'fitness.tile.exercise'),
      if (pct != null) _t('programme.week').replaceAll('{n}', _d('$pct')),
      if (!lead.active) _t('programme.paused'),
    ].join(' · ');
    return SediSoftCard(
      onTap: () => _open(lead),
      child: Row(
        children: [
          Icon(lead.domain == 'nutrition' && !merged ? Icons.restaurant_outlined : Icons.fitness_center_rounded, size: 22, color: const Color(0xFF48551F)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lead.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
                if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 11.5, color: SediSoft.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded, size: 22, color: Color(0xFF48551F)),
        ],
      ),
    );
  }
}
