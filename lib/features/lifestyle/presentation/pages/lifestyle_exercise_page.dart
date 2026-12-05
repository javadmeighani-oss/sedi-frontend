import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/energy_account_dto.dart';
import '../../../../data/dto/lifestyle/programme_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/gate3_user_message_bus.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import '../widgets/programme_card_view.dart';
import 'lifestyle_progress_page.dart';

/// R-133 am.10 / FE-L2 + R-144 (design board «ورزش»): TWO clearly separate boxes.
///  - «تمرینات روزانه»: the burn side of the daily energy account - today's goal ring, REAL «which move» options,
///    a gentle suggestion and the energy before exercise.
///  - «تمرینات حرفه‌ای»: physiotherapy and gym programmes. There is NO manual setup: Sedi builds a programme in chat or by
///    voice, and it then shows here as its own card (the cards arrive with the backend programme read model).
/// Done / energy answers go to the SAME ledger the chat and the notifications read (I7/I8/I10).
class LifestyleExercisePage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleExercisePage({super.key, this.service});

  @override
  State<LifestyleExercisePage> createState() => _LifestyleExercisePageState();
}

class _LifestyleExercisePageState extends State<LifestyleExercisePage> {
  late final LifestyleEnergyService _service = widget.service ?? LifestyleEnergyService();
  EnergyAccount? _account;
  List<ProgrammeCard> _programmes = const [];
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;
  bool _gentleDismissed = false;
  int? _selected; // index of the tapped option
  int? _energy;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([_service.fetchToday(), _service.fetchProgrammes(domain: 'exercise')]);
    if (!mounted) return;
    final r = results[0] as dynamic;
    final programmes = (results[1] as dynamic).data as ProgrammeList?;
    setState(() {
      _programmes = programmes?.programmes ?? _programmes;
      _account = r.data ?? _account;
      _failed = r.data == null && _account == null;
      _loading = false;
      _selected = null;
    });
  }

  void _toChat(String message) {
    Gate3UserMessageBus.instance.publish(message);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  Future<void> _logDone(BurnOption o) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await _service.report(activity: o.activity, minutes: o.minutes, energyBefore: _energy);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      _snack(_t('exercise.logged'));
      await _load();
    } else {
      _snack(_t('exercise.notLogged'));
    }
  }

  Future<void> _saveEnergy(int level) async {
    setState(() => _energy = level);
    final r = await _service.report(energyBefore: level);
    if (!mounted) return;
    _snack(r.ok ? _t('exercise.energy.saved') : _t('exercise.notLogged'));
  }

  void _gentleDone(EnergyAccount a) {
    if (a.burnOptions.isEmpty) {
      _toChat(_t('exercise.seed.done'));
    } else {
      _logDone(a.burnOptions.first);
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final a = _account;
    return SediSoftPage(
      title: _t('exercise.title'),
      onRefresh: _load,
      children: [
        if (_loading && a == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (a == null || _failed)
          SediSoftCard(child: Text(_t('exercise.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else ...[
          _dailyBox(a),
          _professionalBox(),
        ],
      ],
    );
  }

  Widget _boxTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
      );

  Widget _hairline() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Divider(height: 1, thickness: 1, color: Color(0x8CB4BC8A)),
      );

  // ------------------------------------------------------------ daily box

  Widget _dailyBox(EnergyAccount a) {
    final active = !a.withheld && a.state != 'needs';
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _boxTitle(_t('exercise.daily.title')),
          _goalSection(a),
          if (active && a.burnOptions.isNotEmpty) ...[_hairline(), _optionsSection(a)],
          if (active && a.coach.isNotEmpty && !_gentleDismissed) ...[_hairline(), _gentleSection(a)],
          if (active) ...[_hairline(), _energySection()],
          if (a.state != 'needs') ...[
            const SizedBox(height: 12),
            SediCapsuleButton(label: _t('exercise.daily.talk'), onTap: () => _toChat(_t('exercise.seed.daily'))),
          ],
        ],
      ),
    );
  }

  Widget _goalSection(EnergyAccount a) {
    final target = a.burnTarget;
    if (a.withheld || a.state == 'needs' || target == null || target <= 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.line.isNotEmpty) Text(a.line, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediGlass.ink)),
          if (a.state == 'needs') ...[
            const SizedBox(height: 8),
            SediCapsuleButton(label: _t('exercise.needsBtn'), primary: true, onTap: () => _toChat(_t('exercise.seed.needs'))),
          ],
        ],
      );
    }
    final percent = (a.burnFraction * 100).round();
    final left = a.burnLeft ?? 0;
    return Row(
      children: [
        SizedBox(
          width: 76,
          height: 76,
          child: CustomPaint(
            painter: _GoalRing(fraction: a.burnFraction),
            child: Center(child: Text('${_d('$percent')}٪', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SediGlass.inkDeep))),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_t('exercise.goal'), style: const TextStyle(fontSize: 11.5, color: SediSoft.muted)),
              Text(
                left > 0 ? _t('exercise.left').replaceAll('{n}', _d('$left')) : _t('exercise.reached'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SediGlass.inkDeep),
              ),
              const SizedBox(height: 2),
              Text(
                _t('exercise.progress.sentence').replaceAll('{total}', _d('$target')).replaceAll('{p}', _d('$percent')),
                style: const TextStyle(fontSize: 11.5, height: 1.7, color: SediSoft.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _optionsSection(EnergyAccount a) {
    final left = a.burnLeft;
    final title = left != null && left > 0 ? _t('exercise.options.title').replaceAll('{n}', _d('$left')) : _t('exercise.options.plain');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
        const SizedBox(height: 4),
        for (var i = 0; i < a.burnOptions.length; i++) _optionRow(a.burnOptions[i], i, last: i == a.burnOptions.length - 1),
        const SizedBox(height: 6),
        Text(_t('exercise.options.note'), style: const TextStyle(fontSize: 11, height: 1.8, color: SediSoft.muted)),
      ],
    );
  }

  Widget _optionRow(BurnOption o, int index, {required bool last}) {
    final selected = _selected == index;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0x8CB4BC8A)))),
      child: InkWell(
        onTap: () => setState(() => _selected = selected ? null : index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SediGlass.ink)),
                    Text(_t('exercise.minutes').replaceAll('{n}', _d('${o.minutes}')), style: const TextStyle(fontSize: 11, color: SediSoft.muted)),
                  ],
                ),
              ),
              if (selected)
                SizedBox(width: 96, child: SediCapsuleButton(label: _t('exercise.done'), primary: true, height: 34, onTap: _busy ? null : () => _logDone(o)))
              else
                const Icon(Icons.play_circle_outline_rounded, size: 22, color: Color(0xFF48551F)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gentleSection(EnergyAccount a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_t('exercise.gentle.title'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
        const SizedBox(height: 4),
        Text(a.coach, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediGlass.ink)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: SediCapsuleButton(label: _t('exercise.done'), primary: true, height: 36, onTap: _busy ? null : () => _gentleDone(a))),
            const SizedBox(width: 10),
            Expanded(child: SediCapsuleButton(label: _t('exercise.notNow'), height: 36, onTap: () => setState(() => _gentleDismissed = true))),
          ],
        ),
      ],
    );
  }

  Widget _energySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('exercise.energy.title'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var n = 1; n <= 5; n++) ...[
              GestureDetector(
                onTap: () => _saveEnergy(n),
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: _energy == n
                      ? SediSoft.primary(radius: 19)
                      : BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: SediGlass.outline, width: SediGlass.outlineWidth),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFAF0F6D6), Color(0x9EDEE9AA)]),
                        ),
                  child: Text(_d('$n'), style: TextStyle(fontSize: 13, fontWeight: _energy == n ? FontWeight.w700 : FontWeight.w600, color: SediGlass.inkDeep)),
                ),
              ),
              if (n < 5) const SizedBox(width: 8),
            ],
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------ professional box

  /// R-145: nothing is listed here by default - only Sedi's own invitation. There is NO manual setup: the user talks to Sedi
  /// (chat or voice) and every exercise she prepares then appears as ITS OWN card (type, time, count, kcal) linked to the
  /// progress chart (backend programme read model, next package).
  Widget _professionalBox() {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _boxTitle(_t('exercise.proBox.title')),
          Text(_t('exercise.proBox.hint'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: SediGlass.ink)),
          const SizedBox(height: 10),
          SediCapsuleButton(label: _t('exercise.proBox.talk'), primary: true, onTap: () => _toChat(_t('exercise.seed.pro'))),
          // Every programme Sedi prepared: its own box inside this one (R-145 / R-149).
          for (final p in _programmes)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ProgrammeCardView(programme: p, service: _service, onChanged: _load),
            ),
          // The progress chart card lives INSIDE the professional box (R-149); the PDF export is inside the chart.
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LifestyleProgressPage())),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: SediSoft.card(18),
              child: Row(
                children: [
                  const Icon(Icons.show_chart_rounded, size: 22, color: Color(0xFF48551F)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_t('exercise.progress'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep))),
                  const Icon(Icons.chevron_left_rounded, size: 22, color: Color(0xFF48551F)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalRing extends CustomPainter {
  final double fraction;

  const _GoalRing({required this.fraction});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 8..color = SediSoft.track);
    if (fraction <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -1.5708,
      6.28318 * fraction,
      false,
      Paint()..style = PaintingStyle.stroke..strokeWidth = 8..strokeCap = StrokeCap.round..color = const Color(0xFFB8CB55),
    );
  }

  @override
  bool shouldRepaint(covariant _GoalRing old) => old.fraction != fraction;
}
