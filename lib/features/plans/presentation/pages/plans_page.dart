import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/plans/plans_dto.dart';
import '../../../../services/plans/plans_service.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import 'pay_page.dart';

/// R-138: the three plans (Free / Plus / Pro) - names, daily allowance of specialist tasks and (later) prices.
/// Prices stay blank («coming soon») until Javad sets them. Design board 2.
class PlansPage extends StatefulWidget {
  final PlansService? service;

  const PlansPage({super.key, this.service});

  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  late final PlansService _service = widget.service ?? PlansService();
  PlansCatalog? _catalog;
  UsageView? _usage;
  bool _loading = true;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _digits(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      _service.fetchCatalog(_lang),
      _service.fetchUsage(_lang),
    ]);
    if (!mounted) return;
    setState(() {
      _catalog = (results[0].data as PlansCatalog?) ?? _catalog;
      _usage = (results[1].data as UsageView?) ?? _usage;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final plans = _catalog?.plans ?? const <PlanInfo>[];
    final current = _usage?.plan;
    return SediSoftPage(
      title: _t('plans.title'),
      onRefresh: _load,
      children: [
        Text(
          _t('plans.intro'),
          textAlign: TextAlign.justify,
          style: const TextStyle(fontSize: 13.5, height: 1.95, color: SediSoft.muted),
        ),
        if (_loading && plans.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        for (final p in plans) _planCard(p, isCurrent: p.id == current),
        SediSoftCard(
          radius: 26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t('plans.what.title'),
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep),
              ),
              const SizedBox(height: 8),
              Text(
                _t('plans.what.body'),
                textAlign: TextAlign.justify,
                style: const TextStyle(fontSize: 13, height: 1.95, color: SediSoft.muted),
              ),
              const SizedBox(height: 8),
              Text(
                _t('plans.what.free'),
                textAlign: TextAlign.justify,
                style: const TextStyle(fontSize: 13, height: 1.95, color: SediSoft.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _descFor(String id) => _t('plans.$id.desc');

  Widget _planCard(PlanInfo p, {required bool isCurrent}) {
    final isPlus = p.id == 'plus';
    final upgradable = !isCurrent && p.id != 'free';
    final big = p.unlimited ? _t('plans.unlimited') : _digits('${p.dailyLimit ?? 0}');
    return Container(
      decoration: isPlus
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: SediSoft.accentTop, width: 2),
            )
          : null,
      child: SediSoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: SediGlass.inkDeep),
                  ),
                ),
                if (isCurrent)
                  _pill(_t('plans.current'), primary: false)
                else if (isPlus)
                  _pill(_t('plans.recommended'), primary: true),
              ],
            ),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: big,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF48551F)),
                  ),
                  if (!p.unlimited)
                    TextSpan(
                      text: '  ${_t('plans.perDay')}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: SediSoft.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _descFor(p.id),
              textAlign: TextAlign.justify,
              style: const TextStyle(fontSize: 13, height: 1.9, color: SediSoft.muted),
            ),
            if (p.id != 'free') ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: SediSoft.dashed(),
                child: Text(
                  p.hasPrice ? _priceText(p) : _t('plans.price.pending'),
                  style: const TextStyle(fontSize: 13, color: SediSoft.muted),
                ),
              ),
            ],
            if (upgradable) ...[
              const SizedBox(height: 12),
              SediCapsuleButton(
                label: _t(isPlus ? 'plans.upgrade.plus' : 'plans.upgrade.pro'),
                primary: isPlus,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => PayPage(planId: p.id, planName: p.name)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Prices exist in rial in the catalog; shown in toman (rial / 10) with digits for the language.
  String _priceText(PlanInfo p) {
    final monthly = p.priceRial['monthly'];
    if (monthly is! num) return _t('plans.price.pending');
    final toman = (monthly / 10).round();
    final grouped = toman.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    final unit = _lang == 'fa' ? 'تومان' : (_lang == 'ar' ? 'تومان' : 'toman');
    return _digits('$grouped $unit');
  }

  Widget _pill(String text, {required bool primary}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: primary ? SediSoft.primary() : SediSoft.chip(),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: primary ? SediGlass.inkDeep : SediGlass.ink,
        ),
      ),
    );
  }
}
