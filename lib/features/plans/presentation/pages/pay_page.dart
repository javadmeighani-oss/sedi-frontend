import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';

/// R-138 / R-140: the payment-gateway connection page. It is BUILT but NOT ACTIVE (Javad: «ساخته شود اما فعلاً اجرا
/// نشود»): the pay button is disabled and nothing here calls `/plans/checkout`. Prices are blank. Design board 4b.
class PayPage extends StatefulWidget {
  final String? planId;
  final String? planName;

  const PayPage({super.key, this.planId, this.planName});

  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  int _period = 0;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);

  @override
  Widget build(BuildContext context) {
    return SediSoftPage(
      title: _t('pay.title'),
      children: [
        SediSoftCard(
          radius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: SediSoft.secondary(radius: 20),
                child: const Icon(Icons.lock_outline_rounded, size: 20, color: Color(0xFF48551F)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t('pay.notActive.title'),
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _t('pay.notActive.body'),
                      style: const TextStyle(fontSize: 12.5, height: 1.7, color: SediSoft.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: SediSoft.secondary(),
                child: Text(
                  _t('pay.soon'),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: SediSoft.muted),
                ),
              ),
            ],
          ),
        ),
        SediSoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _t('pay.plan'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SediGlass.inkDeep),
              ),
              const SizedBox(height: 10),
              Text(
                widget.planName ?? '',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: SediGlass.inkDeep),
              ),
              const SizedBox(height: 12),
              SediSegmented(
                labels: [_t('pay.monthly'), _t('pay.yearly')],
                selected: _period,
                onChanged: (i) => setState(() => _period = i),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: SediSoft.dashed(),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(_t('pay.amount'), style: const TextStyle(fontSize: 13.5, color: SediSoft.muted)),
                    ),
                    Flexible(
                      child: Text(
                        _t('pay.amount.pending'),
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 12.5, color: SediSoft.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SediSoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _t('pay.method'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SediGlass.inkDeep),
              ),
              const SizedBox(height: 12),
              Container(
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: SediSoft.secondary(),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [SediSoft.accentTop, SediSoft.accentBottom],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t('pay.method.gateway'),
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: SediGlass.ink),
                          ),
                          Text(
                            _t('pay.method.sub'),
                            style: const TextStyle(fontSize: 12, color: SediSoft.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _t('pay.secure'),
                textAlign: TextAlign.justify,
                style: const TextStyle(fontSize: 12.5, height: 1.8, color: SediSoft.muted),
              ),
            ],
          ),
        ),
        SediCapsuleButton(label: _t('pay.button.disabled'), onTap: null, height: 52),
      ],
    );
  }
}
