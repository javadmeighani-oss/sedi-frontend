import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/programme_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';

/// R-148 / R-149: the chart OF ONE programme - done sessions against the planned ones, the weekly and monthly percent, and the
/// PDF export INSIDE the chart card. The export file itself is the R-110 status report (server side, a later step), so the button
/// says so honestly for now.
class LifestyleProgrammeProgressPage extends StatefulWidget {
  final String programmeId;
  final String title;
  final LifestyleEnergyService? service;

  const LifestyleProgrammeProgressPage(
      {super.key,
      required this.programmeId,
      required this.title,
      this.service});

  @override
  State<LifestyleProgrammeProgressPage> createState() =>
      _LifestyleProgrammeProgressPageState();
}

class _LifestyleProgrammeProgressPageState
    extends State<LifestyleProgrammeProgressPage> {
  late final LifestyleEnergyService _service =
      widget.service ?? LifestyleEnergyService();
  static const _ranges = [7, 30, 90];
  int _range = 30;
  ProgrammeProgress? _view;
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
    final r =
        await _service.fetchProgrammeProgress(widget.programmeId, days: _range);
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
      title: widget.title,
      onRefresh: _load,
      children: [
        SediSegmented(
          labels: [
            for (final r in _ranges)
              _t('progress.range').replaceAll('{n}', _d('$r'))
          ],
          selected: _ranges.indexOf(_range),
          onChanged: (i) {
            setState(() => _range = _ranges[i]);
            _load();
          },
        ),
        if (_loading && v == null)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (v == null || _failed)
          SediSoftCard(
              child: Text(_t('progress.error'),
                  style: const TextStyle(
                      fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else
          _chartCard(v),
      ],
    );
  }

  Widget _chartCard(ProgrammeProgress v) {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_t('programme.chart.title'),
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SediGlass.inkDeep)),
          const SizedBox(height: 4),
          Text(
            _t('programme.chart.sessions')
                .replaceAll('{done}', _d('${v.sessionsDone}'))
                .replaceAll('{planned}', _d('${v.sessionsPlanned}')),
            style: const TextStyle(fontSize: 12, color: SediSoft.muted),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 170,
            child: v.hasData
                ? CustomPaint(
                    painter: ProgrammeChartPainter(points: v.points),
                    size: Size.infinite)
                : Center(
                    child: Text(_t('programme.chart.empty'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 12, height: 1.8, color: SediSoft.muted))),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _legend(_t('programme.chart.done'), filled: true),
              const SizedBox(width: 16),
              _legend(_t('programme.chart.planned'), filled: false),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _tile(_t('programme.week').replaceAll('{n}',
                      v.week.percent == null ? '—' : _d('${v.week.percent}')))),
              const SizedBox(width: 8),
              Expanded(
                  child: _tile(_t('programme.month').replaceAll(
                      '{n}',
                      v.month.percent == null
                          ? '—'
                          : _d('${v.month.percent}')))),
            ],
          ),
          const SizedBox(height: 12),
          // The export lives INSIDE the chart (R-149).
          SediCapsuleButton(
            label: _t('programme.export'),
            height: 38,
            onTap: () => ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                    content: Text(_t('programme.export.soon')),
                    duration: const Duration(seconds: 2))),
          ),
        ],
      ),
    );
  }

  Widget _legend(String text, {required bool filled}) {
    return Row(
      children: [
        Container(
          width: 14,
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            color: filled ? const Color(0xFFB8CB55) : null,
            border: filled
                ? null
                : Border.all(color: const Color(0xFF48551F), width: 1.4),
          ),
        ),
        const SizedBox(width: 6),
        Text(text,
            style: const TextStyle(fontSize: 11.5, color: SediSoft.muted)),
      ],
    );
  }

  Widget _tile(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: SediSoft.card(18),
      child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SediGlass.inkDeep))),
    );
  }
}

/// Filled bars = sessions done; an outlined bar behind = sessions planned for the same bucket. Pure drawing, no data logic.
class ProgrammeChartPainter extends CustomPainter {
  final List<ProgrammePoint> points;

  const ProgrammeChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final base = size.height - 4;
    canvas.drawLine(
        Offset(0, base),
        Offset(size.width, base),
        Paint()
          ..color = const Color(0xFFB4BC8A)
          ..strokeWidth = 1);
    final slot = size.width / points.length;
    final barW = (slot * 0.62).clamp(2.0, 22.0);
    final top = points
        .map((p) => p.planned > p.sessions ? p.planned : p.sessions)
        .fold<int>(0, (a, b) => a > b ? a : b);
    if (top <= 0) return;
    final fill = Paint()..color = const Color(0xFFB8CB55);
    final edge = Paint()
      ..color = const Color(0xFF48551F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < points.length; i++) {
      final x = i * slot + (slot - barW) / 2;
      final radius = Radius.circular(barW > 8 ? 6 : 2);
      final planned = (points[i].planned / top) * (size.height - 24);
      final done = (points[i].sessions / top) * (size.height - 24);
      if (planned > 0)
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, base - planned, barW, planned), radius),
            edge);
      if (done > 0)
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, base - done, barW, done), radius),
            fill);
    }
  }

  @override
  bool shouldRepaint(covariant ProgrammeChartPainter old) =>
      old.points != points;
}
