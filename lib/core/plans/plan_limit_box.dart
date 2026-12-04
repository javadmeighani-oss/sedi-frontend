import 'package:flutter/material.dart';

import '../../features/plans/presentation/pages/plans_page.dart';
import '../copy/sedi_copy.dart';
import '../locale/sedi_locale_controller.dart';
import '../navigation/app_navigator.dart';
import '../theme/sedi_glass.dart';
import '../theme/sedi_soft.dart';

/// R-138 am.3 (Javad): when the daily allowance of specialist tasks is used up, the backend answers HTTP 429 with a
/// stable body (`detail` = PLAN_LIMIT_REACHED | FAIR_USE_LIMIT, per-language `messages`, `cta`). Any request that
/// receives it opens ONE friendly box on top of the current page: the message, «upgrade plan» and «maybe later».
/// Fail-open: a problem here never breaks the request that triggered it.
class PlanLimitBox {
  PlanLimitBox._();

  static const String limitCode = 'PLAN_LIMIT_REACHED';
  static const String fairUseCode = 'FAIR_USE_LIMIT';

  static bool _open = false;
  static DateTime? _lastShown;

  /// True for the backend limit body (HTTP 429 with one of the two stable codes).
  static bool isLimitBody(int? statusCode, Map<String, dynamic> body) {
    if (statusCode != 429) return false;
    final detail = '${body['detail'] ?? ''}';
    return detail == limitCode || detail == fairUseCode;
  }

  /// The message of the box in [language]: the backend text when it carries one, else the app catalog.
  static String messageFor(Map<String, dynamic> body, String language) {
    final lang = SediCopy.normalizeLanguage(language);
    final messages = body['messages'];
    if (messages is Map && '${messages[lang] ?? ''}'.trim().isNotEmpty) {
      return '${messages[lang]}';
    }
    final key = '${body['message_key'] ?? ''}';
    if (key.isNotEmpty && SediCopy.entries.containsKey(key)) return SediCopy.t(key, lang);
    return SediCopy.t('plans.limit.free', lang);
  }

  /// [cta] label (`upgrade` / `later`) in [language]; null when the backend sent no call to action (fair use).
  static String? ctaFor(Map<String, dynamic> body, String name, String language) {
    final cta = body['cta'];
    if (cta is! Map) return null;
    final lang = SediCopy.normalizeLanguage(language);
    final item = cta[name];
    if (item is Map && '${item[lang] ?? ''}'.trim().isNotEmpty) return '${item[lang]}';
    return SediCopy.t('plans.limit.cta.$name', lang);
  }

  /// Opens the box (once at a time, never twice within three seconds).
  static void report(Map<String, dynamic> body) {
    try {
      final now = DateTime.now();
      final last = _lastShown;
      if (_open || (last != null && now.difference(last).inSeconds < 3)) return;
      final context = navigatorKey.currentContext;
      if (context == null) return;
      _open = true;
      _lastShown = now;
      showDialog<void>(
        context: context,
        barrierColor: const Color(0xB8FFFFFF),
        builder: (_) => _PlanLimitDialog(body: body),
      ).whenComplete(() => _open = false);
    } catch (_) {
      _open = false;
    }
  }
}

class _PlanLimitDialog extends StatelessWidget {
  final Map<String, dynamic> body;

  const _PlanLimitDialog({required this.body});

  @override
  Widget build(BuildContext context) {
    final lang = SediLocaleController.instance.languageCode;
    final rtl = lang == 'fa' || lang == 'ar';
    final message = PlanLimitBox.messageFor(body, lang);
    final upgrade = PlanLimitBox.ctaFor(body, 'upgrade', lang);
    final later = PlanLimitBox.ctaFor(body, 'later', lang) ?? SediCopy.t('plans.limit.cta.later', lang);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22),
        child: SediSoftCard(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                message,
                textAlign: TextAlign.justify,
                style: const TextStyle(
                  fontSize: 15.5,
                  height: 1.95,
                  fontWeight: FontWeight.w600,
                  color: SediGlass.inkDeep,
                ),
              ),
              const SizedBox(height: 18),
              if (upgrade != null) ...[
                SediCapsuleButton(
                  label: upgrade,
                  primary: true,
                  onTap: () {
                    Navigator.of(context).pop();
                    final nav = navigatorKey.currentState;
                    nav?.push(MaterialPageRoute<void>(builder: (_) => const PlansPage()));
                  },
                ),
                const SizedBox(height: 10),
              ],
              SediCapsuleButton(label: later, onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}
