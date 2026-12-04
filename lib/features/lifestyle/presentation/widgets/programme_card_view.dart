import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/programme_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/gate3_user_message_bus.dart';
import '../pages/lifestyle_programme_progress_page.dart';

/// R-149 (R-145..R-148): ONE programme Sedi prepared with the user, in its OWN box - the name, how to run it (every step with
/// its time, minutes and kcal), the weekly / monthly progress, a feedback control, talk-to-Sedi and the chart of THIS programme.
/// Feedback and «done» go to the same ledger the chat and the notifications read (I7/I8/I10); the PDF export is shown inside the chart.
class ProgrammeCardView extends StatefulWidget {
  final ProgrammeCard programme;
  final LifestyleEnergyService service;
  final Future<void> Function() onChanged;

  const ProgrammeCardView(
      {super.key,
      required this.programme,
      required this.service,
      required this.onChanged});

  @override
  State<ProgrammeCardView> createState() => _ProgrammeCardViewState();
}

class _ProgrammeCardViewState extends State<ProgrammeCardView> {
  static const _ratings = ['easy', 'ok', 'hard', 'unsuitable', 'pain'];
  bool _busy = false;
  String? _rating;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  Future<void> _done(ProgrammeItem item) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r =
        await widget.service.markProgrammeDone(widget.programme.id, item.key);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(r.ok ? _t('programme.done.saved') : _t('programme.done.failed'));
    if (r.ok) await widget.onChanged();
  }

  Future<void> _feedback(String rating) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _rating = rating;
    });
    final r =
        await widget.service.sendProgrammeFeedback(widget.programme.id, rating);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(r.ok ? _t('programme.done.saved') : _t('programme.done.failed'));
    if (r.ok) await widget.onChanged();
  }

  void _talk() {
    Gate3UserMessageBus.instance.publish(
        _t('programme.seed').replaceAll('{title}', widget.programme.title));
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.programme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SediSoft.card(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(p.title,
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: SediGlass.inkDeep))),
              if (!p.active)
                Text(_t('programme.paused'),
                    style:
                        const TextStyle(fontSize: 11.5, color: SediSoft.muted)),
            ],
          ),
          if (p.week.percent != null || p.month.percent != null) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              children: [
                if (p.week.percent != null)
                  Text(
                      _t('programme.week')
                          .replaceAll('{n}', _d('${p.week.percent}')),
                      style: const TextStyle(
                          fontSize: 11.5, color: SediSoft.muted)),
                if (p.month.percent != null)
                  Text(
                      _t('programme.month')
                          .replaceAll('{n}', _d('${p.month.percent}')),
                      style: const TextStyle(
                          fontSize: 11.5, color: SediSoft.muted)),
              ],
            ),
          ],
          if (p.items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_t('programme.items.title'),
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: SediGlass.inkDeep)),
            for (var i = 0; i < p.items.length; i++)
              _itemRow(p, p.items[i], last: i == p.items.length - 1),
          ],
          if (p.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(p.note,
                textAlign: TextAlign.justify,
                style: const TextStyle(
                    fontSize: 12, height: 1.8, color: SediGlass.ink)),
          ],
          const SizedBox(height: 10),
          Text(_t('programme.feedback.title'),
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: SediGlass.inkDeep)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _ratings)
                _chip(_t('programme.rating.$r'),
                    selected: (_rating ?? p.lastRating) == r,
                    onTap: () => _feedback(r))
            ],
          ),
          const SizedBox(height: 12),
          SediCapsuleButton(
              label: _t('programme.talk'), height: 38, onTap: _talk),
          const SizedBox(height: 8),
          SediCapsuleButton(
            label: _t('programme.chart'),
            primary: true,
            height: 38,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => LifestyleProgrammeProgressPage(
                  programmeId: p.id, title: p.title, service: widget.service),
            )),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(ProgrammeCard p, ProgrammeItem item, {required bool last}) {
    final detail = <String>[
      if (item.time.isNotEmpty) _d(item.time),
      if (item.minutes > 0)
        _t('exercise.minutes').replaceAll('{n}', _d('${item.minutes}')),
      if (item.kcal > 0)
        _t('programme.kcal').replaceAll('{n}', _d('${item.kcal}')),
    ].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0x8CB4BC8A)))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name.isEmpty ? p.title : item.name,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: SediGlass.ink)),
                  if (detail.isNotEmpty)
                    Text(detail,
                        style: const TextStyle(
                            fontSize: 11, color: SediSoft.muted)),
                ],
              ),
            ),
            if (p.active)
              SizedBox(
                  width: 92,
                  child: SediCapsuleButton(
                      label: _t('programme.done'),
                      height: 32,
                      onTap: _busy ? null : () => _done(item))),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, {bool selected = false, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: _busy ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: selected
            ? SediSoft.primary(radius: 16)
            : BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: SediGlass.outline, width: SediGlass.outlineWidth),
                color: const Color(0xFFF1F6D8),
              ),
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: SediGlass.inkDeep)),
      ),
    );
  }
}
