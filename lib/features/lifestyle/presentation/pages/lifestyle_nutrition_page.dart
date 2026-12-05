import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../../data/dto/lifestyle/programme_dto.dart';
import '../../../../services/lifestyle/lifestyle_energy_service.dart';
import '../../../gate3_interactive/presentation/gate3_user_message_bus.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import '../widgets/programme_card_view.dart';

/// R-149 (supersedes the R-133 «حساب امروز» page): the nutrition page is ONE box - «prepare the nutrition programme that suits
/// you» - that opens the conversation with Sedi. Whatever the user has in mind is prepared in chat (by questions, never in one
/// breath); the next time the user comes here the programmes are shown, each in its OWN card with the name it was given, how to
/// run it, talk-to-Sedi, feedback, its own progress chart and the PDF export. The daily energy account itself keeps living in the
/// chat and in the notifications (the same ledger, I7/I8/I10) - only its page cards are gone.
class LifestyleNutritionPage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleNutritionPage({super.key, this.service});

  @override
  State<LifestyleNutritionPage> createState() => _LifestyleNutritionPageState();
}

class _LifestyleNutritionPageState extends State<LifestyleNutritionPage> {
  late final LifestyleEnergyService _service =
      widget.service ?? LifestyleEnergyService();
  List<ProgrammeCard> _programmes = const [];
  bool _loading = true;

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.fetchProgrammes(domain: 'nutrition');
    if (!mounted) return;
    setState(() {
      _programmes = r.data?.programmes ?? _programmes;
      _loading = false;
    });
  }

  void _toChat(String message) {
    Gate3UserMessageBus.instance.publish(message);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return SediSoftPage(
      title: _t('nutrition.title'),
      onRefresh: _load,
      children: [
        SediSoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_t('nutrition.programs.title'),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: SediGlass.inkDeep)),
              ),
              Text(_t('nutrition.programs.hint'),
                  textAlign: TextAlign.justify,
                  style: const TextStyle(
                      fontSize: 13,
                      height: 1.9,
                      fontWeight: FontWeight.w600,
                      color: SediGlass.ink)),
              const SizedBox(height: 10),
              SediCapsuleButton(
                  label: _t('nutrition.programs.talk'),
                  primary: true,
                  onTap: () => _toChat(_t('nutrition.seed.program'))),
            ],
          ),
        ),
        if (_loading && _programmes.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else
          for (final p in _programmes)
            ProgrammeCardView(
                programme: p, service: _service, onChanged: _load),
      ],
    );
  }
}
