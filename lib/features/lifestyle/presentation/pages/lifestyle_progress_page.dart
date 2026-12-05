import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/energy_account_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';

/// R-133 am.6 / FE-L2 (design board «پیشرفت — نمودار»): the CHART OF CHANGE read from the user's lifelong ledger - activity
/// energy as bars, weight as a line, three summary tiles and one calm sentence from Sedi. Only what the user logged
/// (in chat, in the app, or by a notification answer) is drawn; nothing is invented.
class LifestyleProgressPage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleProgressPage({super.key, this.service});

  @override
  State<LifestyleProgressPage> createState() => _LifestyleProgressPageState();
}

class _LifestyleProgressPageState extends State<LifestyleProgressPage> {
  late final LifestyleEnergyService _service = widget.service ?? LifestyleEnergyService();
  static const _ranges = [7, 30, 90];
  int _range = 30;
  ProgressView? _view;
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
    setState(() => _loading = true);
    final r = await _service.fetchProgress(_range);
    if (!mounted) return;
    setState(() {
      _view = r.data ?? _view;
      _failed = r.data == null && _view == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    return SediSoftPage(
      title: _t('progress.title'),
      onRefresh: _load,
      children: [
        SediSegmented(
          labels: [for (final r in _ranges) _t('progress.range').replaceAll('{n}', _d('$r'))],
          selected: _ranges.indexOf(_range),
          onChanged: (i) {
            setState(() => _range = _ranges[i]);
            _load();
          },
        ),
        if (_loading && v == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (v == null || _failed)
          SediSoftCard(child: Text(_t('progress.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else ...[
          _chartCard(v),
          _stats(v),
          _seeCard(v),
          Text(_t('progress.footer'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: SediSoft.muted)),
        ],
      ],
    );
  }

  Widget _chartCard(ProgressView v) {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(_t('progress.chart.title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: SediGlass.inkDeep))),
              Text(_t(v.step >= 7 ? 'progress.step.week' : 'progress.step.day'), style: const TextStyle(fontSize: 11, color: SediSoft.muted)),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 170,
            child: v.hasData
                ? CustomPaint(painter: ProgressChartPainter(points: v.points), size: Size.infinite)
                : Center(child: Text(_t('progress.see.empty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, height: 1.8, color: SediSoft.muted))),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _legend(_t('progress.legend.burn'), bar: true),
              const SizedBox(width: 16),
              _legend(_t('progress.legend.weight'), bar: false),
            ],
          ),
          // R-149: the export sits INSIDE the progress chart (the file itself is the R-110 status report, a later step).
          const SizedBox(height: 12),
          SediCapsuleButton(
            label: _t('programme.export'),
            height: 38,
            onTap: () => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_t('programme.export.soon')), duration: const Duration(seconds: 2))),
          ),
        ],
      ),
    );
  }

  Widget _legend(String text, {required bool bar}) {
    return Row(
      children: [
        Container(
          width: 14,
          height: bar ? 10 : 3,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(bar ? 3 : 2),
            color: bar ? SediSoft.accentTop : const Color(0xFF48551F),
          ),
        ),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 11.5, color: SediSoft.muted)),
      ],
    );
  }

  Widget _stats(ProgressView v) {
    String weight() {
      final c = v.weightChangeKg;
      if (c == null) return _t('progress.stat.none');
      final sign = c > 0 ? '+' : (c < 0 ? '−' : '');
      return _t('progress.stat.kg').replaceAll('{n}', _d('$sign${c.abs().toStringAsFixed(1)}'));
    }

    final avg = v.burnKcal > 0 ? _t('progress.stat.perDay').replaceAll('{n}', _d('${v.avgBurnPerDay}')) : _t('progress.stat.none');
    final mood = v.energyAvg == null ? _t('progress.stat.none') : _t('progress.stat.of5').replaceAll('{n}', _d(v.energyAvg!.toStringAsFixed(1)));
    return Row(
      children: [
        Expanded(child: _tile(_t('progress.stat.weight'), weight())),
        const SizedBox(width: 8),
        Expanded(child: _tile(_t('progress.stat.avg'), avg)),
        const SizedBox(width: 8),
        Expanded(child: _tile(_t('progress.stat.mood'), mood)),
      ],
    );
  }

  Widget _tile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: SediSoft.card(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: SediSoft.muted)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          ),
        ],
      ),
    );
  }

  Widget _seeCard(ProgressView v) {
    final String text;
    if (!v.hasData) {
      text = _t('progress.see.empty');
    } else if ((v.weightChangeKg ?? 0) < 0 && v.activeDays > 0) {
      text = _t('progress.see.down');
    } else {
      text = _t('progress.see.moving').replaceAll('{n}', _d('${v.activeDays}'));
    }
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_t('progress.see.title'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediGlass.ink)),
        ],
      ),
    );
  }
}

/// Bars = activity energy per bucket; line = weight (the last known value). Pure drawing, no data logic.
class ProgressChartPainter extends CustomPainter {
  final List<ProgressPoint> points;

  const ProgressChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final base = size.height - 4;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), Paint()..color = const Color(0xFFB4BC8A)..strokeWidth = 1);
    final slot = size.width / points.length;
    final barW = (slot * 0.62).clamp(2.0, 22.0);
    final maxBurn = points.map((p) => p.burnKcal).fold<int>(0, (a, b) => a > b ? a : b);
    final bar = Paint()..color = const Color(0xFFB8CB55);
    if (maxBurn > 0) {
      for (var i = 0; i < points.length; i++) {
        final h = (points[i].burnKcal / maxBurn) * (size.height - 24);
        if (h <= 0) continue;
        final x = i * slot + (slot - barW) / 2;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, base - h, barW, h), Radius.circular(barW > 8 ? 6 : 2)), bar);
      }
    }
    final ws = <int, double>{
      for (var i = 0; i < points.length; i++)
        if (points[i].weightKg != null) i: points[i].weightKg!,
    };
    if (ws.isEmpty) return;
    final minW = ws.values.reduce((a, b) => a < b ? a : b);
    final maxW = ws.values.reduce((a, b) => a > b ? a : b);
    final span = (maxW - minW).abs() < 0.05 ? 1.0 : (maxW - minW);
    Offset at(int i) => Offset(i * slot + slot / 2, 12 + (1 - ((ws[i]! - minW) / span)) * (size.height - 40));
    final line = Paint()
      ..color = const Color(0xFF48551F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    var first = true;
    for (final i in ws.keys) {
      final o = at(i);
      if (first) {
        path.moveTo(o.dx, o.dy);
        first = false;
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(path, line);
    canvas.drawCircle(at(ws.keys.last), 5, Paint()..color = const Color(0xFF48551F));
  }

  @override
  bool shouldRepaint(covariant ProgressChartPainter old) => old.points != points;
}
