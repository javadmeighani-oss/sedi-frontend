import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/plans/plans_dto.dart';
import '../../../../services/plans/plans_service.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import 'plans_page.dart';

/// R-138: «my usage» - plan, today's used / allowed specialist tasks and this month's total. Design board 3.
/// Also exposes [PlanSummaryCard], the compact subscription card of the profile icon page.
class UsagePage extends StatefulWidget {
  final PlansService? service;

  const UsagePage({super.key, this.service});

  @override
  State<UsagePage> createState() => _UsagePageState();
}

class _UsagePageState extends State<UsagePage> {
  late final PlansService _service = widget.service ?? PlansService();
  UsageView? _usage;
  bool _loading = true;
  bool _failed = false;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.fetchUsage(_lang);
    if (!mounted) return;
    setState(() {
      _usage = r.data ?? _usage;
      _failed = r.data == null && _usage == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final usage = _usage;
    return SediSoftPage(
      title: _t('usage.title'),
      onRefresh: _load,
      children: [
        if (_loading && usage == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (usage == null || _failed)
          SediSoftCard(
            child: Text(
              _t('usage.error'),
              style: const TextStyle(
                  fontSize: 13.5, height: 1.9, color: SediSoft.muted),
            ),
          )
        else ...[
          PlanSummaryCard(usage: usage, lang: _lang),
          SediSoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _monthText(usage),
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: SediGlass.inkDeep),
                ),
                const SizedBox(height: 8),
                Text(
                  _t('usage.freeNote'),
                  textAlign: TextAlign.justify,
                  style: const TextStyle(
                      fontSize: 13, height: 1.9, color: SediSoft.muted),
                ),
              ],
            ),
          ),
        ],
        SediCapsuleButton(
          label: _t('usage.seePlans'),
          primary: true,
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const PlansPage())),
        ),
      ],
    );
  }

  String _monthText(UsageView u) => SediCopy.t('usage.month', _lang).replaceAll(
      '{n}',
      CalendarDateMath.localizeDigitsForLanguage('${u.usedThisMonth}', _lang));
}

/// The «my plan» card: plan pill, a progress ring of today's allowance and the reset sentence.
class PlanSummaryCard extends StatelessWidget {
  final UsageView usage;
  final String lang;

  /// Optional controls drawn INSIDE the card under the ring (the profile card holds its two buttons here - Javad 2026-12-05).
  final Widget? footer;

  /// R-144: the profile card shows ONLY the title, the plan pill and its two buttons - the details live in «see plans».
  final bool compact;

  const PlanSummaryCard(
      {super.key,
      required this.usage,
      required this.lang,
      this.footer,
      this.compact = false});

  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, lang);

  @override
  Widget build(BuildContext context) {
    final limit = usage.dailyLimit;
    final unlimited = usage.unlimited || limit == null;
    final title = unlimited
        ? SediCopy.t('usage.today.unlimited', lang)
            .replaceAll('{used}', _d('${usage.usedToday}'))
        : SediCopy.t('usage.today', lang)
            .replaceAll('{used}', _d('${usage.usedToday}'))
            .replaceAll('{limit}', _d('$limit'));
    final reset = unlimited
        ? null
        : SediCopy.t('usage.reset', lang).replaceAll('{limit}', _d('$limit'));
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  SediCopy.t('usage.card.title', lang),
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: SediGlass.inkDeep),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: SediSoft.chip(),
                child: Text(
                  usage.planName,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: SediGlass.ink),
                ),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 60,
                  height: 60,
                  child: CustomPaint(
                    painter: _RingPainter(
                        fraction: unlimited ? 0 : usage.usedFraction),
                    child: Center(
                      child: Text(
                        unlimited
                            ? _d('${usage.usedToday}')
                            : _d('${usage.usedToday}/$limit'),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: SediGlass.inkDeep),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: SediGlass.ink),
                      ),
                      if (reset != null) ...[
                        const SizedBox(height: 4),
                        Text(reset,
                            style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.7,
                                color: SediSoft.muted)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;

  const _RingPainter({required this.fraction});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 5;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = SediSoft.track;
    canvas.drawCircle(c, r, track);
    if (fraction <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = SediSoft.accentDeep;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -1.5708,
        6.28318 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.fraction != fraction;
}

/// The subscription card of the profile icon page (R-138): today's allowance + «see plans» / «my usage».
/// Fail-open: when the usage cannot be read the card is simply not shown.
class ProfilePlanCard extends StatefulWidget {
  final PlansService? service;

  const ProfilePlanCard({super.key, this.service});

  @override
  State<ProfilePlanCard> createState() => _ProfilePlanCardState();
}

class _ProfilePlanCardState extends State<ProfilePlanCard> {
  late final PlansService _service = widget.service ?? PlansService();
  UsageView? _usage;

  String get _lang => SediLocaleController.instance.languageCode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.fetchUsage(_lang);
    if (!mounted || r.data == null) return;
    setState(() => _usage = r.data);
  }

  @override
  Widget build(BuildContext context) {
    final usage = _usage;
    if (usage == null) return const SizedBox.shrink();
    return PlanSummaryCard(
      usage: usage,
      lang: _lang,
      compact: true,
      footer: Row(
        children: [
          Expanded(
            child: SediCapsuleButton(
              label: SediCopy.t('usage.seePlans', _lang),
              primary: true,
              height: 36,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PlansPage())),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SediCapsuleButton(
              label: SediCopy.t('usage.title', _lang),
              height: 36,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const UsagePage())),
            ),
          ),
        ],
      ),
    );
  }
}
