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

/// R-159 (Javad 2026-12-06): the exercise page is ONE invitation box - «تمریناتت را شروع کن» - and, under it, every programme the user built with
/// Sedi, each as its own named tile («تمرینات صبحگاهی», «تمرینات خانگی فیزیوتراپی»). The «daily» and «professional» sections are gone. Opening a tile shows
/// its moves, weekdays, done / not-done with the reason, the foods that go with it, the progress chart and the export (the detail page).
/// There is NO manual setup: the user talks to Sedi (chat or voice) and the programme appears here.
class LifestyleExercisePage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleExercisePage({super.key, this.service});

  @override
  State<LifestyleExercisePage> createState() => _LifestyleExercisePageState();
}

class _LifestyleExercisePageState extends State<LifestyleExercisePage> {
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
    final r = await _service.fetchProgrammes(domain: 'exercise');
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

  Future<void> _open(ProgrammeCard p) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LifestyleProgrammeDetailPage(programmeId: p.id, title: p.title, service: _service),
    ));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return SediSoftPage(
      title: _t('exercise.title'),
      onRefresh: _load,
      children: [
        _startBox(),
        const SizedBox(height: 14),
        if (_loading && _programmes.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (_failed)
          SediSoftCard(child: Text(_t('exercise.list.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else if (_programmes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(_t('exercise.list.empty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Text(_t('exercise.list.title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
          ),
          for (final p in _programmes)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: _tile(p)),
        ],
      ],
    );
  }

  Widget _startBox() {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(_t('exercise.start.title'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
          ),
          Text(_t('exercise.start.hint'), style: const TextStyle(fontSize: 13, height: 1.8, fontWeight: FontWeight.w600, color: SediGlass.ink)),
          const SizedBox(height: 10),
          SediCapsuleButton(label: _t('exercise.proBox.talk'), primary: true, onTap: () => _toChat(_t('exercise.seed.pro'))),
        ],
      ),
    );
  }

  Widget _tile(ProgrammeCard p) {
    final pct = p.week.percent;
    final sub = <String>[
      if (pct != null) _t('programme.week').replaceAll('{n}', _d('$pct')),
      if (!p.active) _t('programme.paused'),
    ].join(' · ');
    return SediSoftCard(
      onTap: () => _open(p),
      child: Row(
        children: [
          const Icon(Icons.fitness_center_rounded, size: 22, color: Color(0xFF48551F)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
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
