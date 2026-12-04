import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/energy_account_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/gate3_user_message_bus.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import 'lifestyle_progress_page.dart';

/// R-133 am.10 / FE-L2 (design board «ورزش — حرکت امروز»): the burn side of the daily energy account - today's goal ring,
/// REAL «which move» options (activity + minutes, fitted to the user), a gentle suggestion, the energy before exercise,
/// and the place of the professional / physiotherapy programmes ("soon"). Done / energy answers go to the SAME ledger the
/// chat and the notifications read (I7/I8/I10), and the chart of change reads it back.
class LifestyleExercisePage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleExercisePage({super.key, this.service});

  @override
  State<LifestyleExercisePage> createState() => _LifestyleExercisePageState();
}

class _LifestyleExercisePageState extends State<LifestyleExercisePage> {
  late final LifestyleEnergyService _service = widget.service ?? LifestyleEnergyService();
  EnergyAccount? _account;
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
    final r = await _service.fetchToday();
    if (!mounted) return;
    setState(() {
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
          _goalCard(a),
          if (!a.withheld && a.state != 'needs') ...[
            if (a.burnOptions.isNotEmpty) _optionsCard(a),
            if (a.coach.isNotEmpty && !_gentleDismissed) _gentleCard(a),
            _energyCard(),
          ],
          _programCard('exercise.physio'),
          _programCard('exercise.pro'),
          SediCapsuleButton(
            label: _t('exercise.progress'),
            primary: true,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LifestyleProgressPage())),
          ),
        ],
      ],
    );
  }

  Widget _goalCard(EnergyAccount a) {
    final target = a.burnTarget;
    if (a.withheld || a.state == 'needs' || target == null || target <= 0) {
      return SediSoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_t('exercise.goal'), style: const TextStyle(fontSize: 12, color: SediSoft.muted)),
            const SizedBox(height: 4),
            if (a.line.isNotEmpty) Text(a.line, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediGlass.ink)),
            if (a.state == 'needs') ...[
              const SizedBox(height: 8),
              SediCapsuleButton(label: _t('exercise.needsBtn'), primary: true, onTap: () => _toChat(_t('exercise.seed.needs'))),
            ],
          ],
        ),
      );
    }
    final percent = (a.burnFraction * 100).round();
    final left = a.burnLeft ?? 0;
    return SediSoftCard(
      child: Row(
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
      ),
    );
  }

  Widget _optionsCard(EnergyAccount a) {
    final left = a.burnLeft;
    final title = left != null && left > 0 ? _t('exercise.options.title').replaceAll('{n}', _d('$left')) : _t('exercise.options.plain');
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          const SizedBox(height: 4),
          for (var i = 0; i < a.burnOptions.length; i++) _optionRow(a.burnOptions[i], i, last: i == a.burnOptions.length - 1),
          const SizedBox(height: 6),
          Text(_t('exercise.options.note'), style: const TextStyle(fontSize: 11, height: 1.8, color: SediSoft.muted)),
        ],
      ),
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

  Widget _gentleCard(EnergyAccount a) {
    return SediSoftCard(
      child: Column(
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
      ),
    );
  }

  Widget _energyCard() {
    return SediSoftCard(
      child: Column(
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
                        : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x80BEC696)), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFAF0F6D6), Color(0x9EDEE9AA)])),
                    child: Text(_d('$n'), style: TextStyle(fontSize: 13, fontWeight: _energy == n ? FontWeight.w700 : FontWeight.w600, color: SediGlass.inkDeep)),
                  ),
                ),
                if (n < 5) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// A programme slot (physiotherapy, gym / professional): the card shape is the generic «programme card» of the design;
  /// the programmes themselves arrive in later packages, so the slot says «soon» and invents nothing (R-134).
  Widget _programCard(String titleKey) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFB4BC8A)),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFFFF), Color(0xFFF6F8F0)]),
      ),
      child: Row(
        children: [
          Expanded(child: Text(_t(titleKey), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: SediSoft.muted))),
          Text(_t('exercise.soon'), style: const TextStyle(fontSize: 12, color: SediSoft.muted)),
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
