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

/// R-133 am.10 / FE-L1 (design board «تغذیه — حساب امروز»): the nutrition page is the DAILY ENERGY ACCOUNT, not a fixed
/// meal-by-meal plan - what was recorded today, real food ideas for what is left (per time of day, the user's own foods
/// can replace any row), and the weekly weight. It reads and writes the SAME ledger the chat and the notifications use
/// (I7/I8/I10), so a meal added here is known in chat at once and the other way round.
class LifestyleNutritionPage extends StatefulWidget {
  final LifestyleEnergyService? service;

  const LifestyleNutritionPage({super.key, this.service});

  @override
  State<LifestyleNutritionPage> createState() => _LifestyleNutritionPageState();
}

class _LifestyleNutritionPageState extends State<LifestyleNutritionPage> {
  late final LifestyleEnergyService _service = widget.service ?? LifestyleEnergyService();
  final _ownCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  EnergyAccount? _account;
  MealsView _meals = const MealsView();
  EatOptions? _options;
  final Map<int, FoodRow> _replaced = {};
  String _slot = _defaultSlot();
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;

  static const _slots = ['breakfast', 'lunch', 'dinner', 'snack', 'drink'];

  static String _defaultSlot() {
    final h = DateTime.now().hour;
    if (h < 11) return 'breakfast';
    if (h < 15) return 'lunch';
    if (h < 18) return 'snack';
    return 'dinner';
  }

  String get _lang => SediLocaleController.instance.languageCode;
  String _t(String key) => SediCopy.t(key, _lang);
  String _d(String s) => CalendarDateMath.localizeDigitsForLanguage(s, _lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ownCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final results = await Future.wait([_service.fetchToday(), _service.fetchMeals()]);
    if (!mounted) return;
    final account = results[0].data as EnergyAccount?;
    final meals = results[1].data as MealsView?;
    setState(() {
      _account = account ?? _account;
      _meals = meals ?? _meals;
      _failed = account == null && _account == null;
      _loading = false;
    });
    await _loadOptions();
  }

  Future<void> _loadOptions() async {
    final account = _account;
    if (account == null || account.withheld) return;
    final r = await _service.fetchEatOptions(slot: _slot);
    if (!mounted) return;
    setState(() {
      _options = r.data;
      _replaced.clear();
    });
  }

  void _toChat(String message) {
    Gate3UserMessageBus.instance.publish(message);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  Future<void> _logFood(FoodRow row) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await _service.addMeal(items: [row], slot: _slot == 'drink' ? null : _slot);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      _snack(_t('nutrition.logged'));
      await _load();
    } else {
      _snack(_t('nutrition.notLogged'));
    }
  }

  Future<void> _addOwn() async {
    final text = _ownCtrl.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final r = await _service.addMeal(text: text, slot: _slot == 'drink' ? null : _slot);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      _ownCtrl.clear();
      _snack(_t('nutrition.logged'));
      await _load();
    } else if (r.error?.code == 'NOT_RECOGNISED') {
      _snack(_t('nutrition.toChat'));
      _toChat(_t('nutrition.seed.food').replaceAll('{food}', text));
    } else {
      _snack(_t('nutrition.notLogged'));
    }
  }

  Future<void> _saveWeight() async {
    final raw = _weightCtrl.text.trim().replaceAll('٫', '.').replaceAll(',', '.');
    final kg = double.tryParse(CalendarDateMath.localizeDigitsForLanguage(raw, 'en'));
    if (kg == null || kg < 20 || kg > 400) {
      _snack(_t('nutrition.weight.bad'));
      return;
    }
    setState(() => _busy = true);
    final r = await _service.saveWeight(kg);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      _weightCtrl.clear();
      _snack(_t('nutrition.weight.saved'));
    } else {
      _snack(_t('nutrition.notLogged'));
    }
  }

  Future<void> _replace(int index) async {
    final mine = _meals.myFoods;
    final picked = await showModalBottomSheet<FoodRow>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Directionality(
        textDirection: SediSoftPage.isRtlLanguage(_lang) ? TextDirection.rtl : TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_t('nutrition.replace.title'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
              const SizedBox(height: 10),
              if (mine.isEmpty)
                Text(_t('nutrition.own.hint'), style: const TextStyle(fontSize: 12.5, color: SediSoft.muted))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final f in mine) _chip('${f.name} ≈ ${_d('${f.kcal}')}', onTap: () => Navigator.of(ctx).pop(f))],
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _replaced[index] = picked);
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return SediSoftPage(
      title: _t('nutrition.title'),
      onRefresh: _load,
      children: [
        if (_loading && account == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (account == null || _failed)
          SediSoftCard(child: Text(_t('nutrition.error'), style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)))
        else ...[
          _accountCard(account),
          if (!account.withheld) _suggestCard(account),
          _weightCard(),
          SediCapsuleButton(
            label: _t('exercise.progress'),
            primary: true,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LifestyleProgressPage())),
          ),
        ],
      ],
    );
  }

  Widget _accountCard(EnergyAccount a) {
    final rows = _meals.meals;
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(_t('nutrition.account.title'),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
              const Spacer(),
              if (a.hasRange)
                Flexible(
                  child: Text(
                    _t('nutrition.goal').replaceAll('{low}', _d('${a.low}')).replaceAll('{high}', _d('${a.high}')),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontSize: 11, color: SediSoft.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (a.hasRange) ...[
            _bigNumber(a),
            const SizedBox(height: 8),
            _bar(a.eatenFraction),
            const SizedBox(height: 8),
          ] else if (a.line.isNotEmpty)
            Text(a.line, textAlign: TextAlign.justify, style: const TextStyle(fontSize: 12.5, height: 1.9, color: SediSoft.muted)),
          if (a.state == 'needs') ...[
            const SizedBox(height: 6),
            Text(_t('nutrition.needs'), style: const TextStyle(fontSize: 12, height: 1.8, color: SediSoft.muted)),
            const SizedBox(height: 8),
            SediCapsuleButton(label: _t('nutrition.needsBtn'), primary: true, onTap: () => _toChat(_t('nutrition.seed.needs'))),
          ],
          if (!a.withheld && a.state != 'needs') ...[
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(_t('nutrition.empty'), style: const TextStyle(fontSize: 12, color: SediSoft.muted)),
              )
            else
              for (var i = 0; i < rows.length; i++) _mealRow(rows[i], last: i == rows.length - 1),
            const SizedBox(height: 8),
            SediCapsuleButton(label: _t('nutrition.logChat'), primary: true, onTap: () => _toChat(_t('nutrition.seed.log'))),
          ],
        ],
      ),
    );
  }

  Widget _bigNumber(EnergyAccount a) {
    final over = a.status == 'over';
    final within = a.status == 'within';
    final left = a.leftToLow ?? a.leftToHigh ?? 0;
    return Text.rich(
      TextSpan(children: [
        TextSpan(
          text: over || within ? '' : '${_d('$left')} ',
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Color(0xFF48551F)),
        ),
        TextSpan(
          text: over ? _t('nutrition.over') : (within ? _t('nutrition.within') : _t('nutrition.left')),
          style: TextStyle(
            fontSize: over || within ? 15 : 12.5,
            fontWeight: FontWeight.w600,
            color: over || within ? const Color(0xFF48551F) : SediSoft.muted,
          ),
        ),
      ]),
    );
  }

  Widget _bar(double fraction) {
    return Container(
      height: 10,
      decoration: BoxDecoration(color: SediSoft.track, borderRadius: BorderRadius.circular(5)),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: fraction <= 0 ? 0.001 : fraction,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF869531), Color(0xFFB8CB55)]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mealRow(MealRow m, {required bool last}) {
    final slotKey = const {'breakfast', 'lunch', 'dinner', 'snack'}.contains(m.slot) ? m.slot! : 'other';
    final names = m.items.map((f) => f.name).join('، ');
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: Color(0x8CB4BC8A))),
      ),
      child: Row(
        children: [
          Expanded(child: Text('${_t('nutrition.slot.$slotKey')}: $names', style: const TextStyle(fontSize: 12.5, color: SediGlass.ink))),
          const SizedBox(width: 8),
          Text(_d('${m.kcal}'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: SediGlass.ink)),
        ],
      ),
    );
  }

  Widget _suggestCard(EnergyAccount a) {
    final o = _options;
    final left = a.leftToLow ?? a.leftToHigh;
    final title = _slot != 'drink' && left != null && left > 0
        ? _t('nutrition.suggest.title').replaceAll('{n}', _d('$left'))
        : _t('nutrition.suggest.plain');
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in _slots)
                _chip(_t('nutrition.slot.$s'), selected: s == _slot, onTap: () {
                  setState(() => _slot = s);
                  _loadOptions();
                }),
            ],
          ),
          const SizedBox(height: 4),
          if (o == null)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
          else if (o.needsAllergies) ...[
            const SizedBox(height: 6),
            Text(_t('nutrition.allergyFirst'), style: const TextStyle(fontSize: 12, height: 1.8, color: SediSoft.muted)),
            const SizedBox(height: 8),
            SediCapsuleButton(label: _t('nutrition.needsBtn'), primary: true, onTap: () => _toChat(_t('nutrition.seed.needs'))),
          ] else if (o.options.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(_t('nutrition.noOptions'), style: const TextStyle(fontSize: 12, color: SediSoft.muted)))
          else
            for (var i = 0; i < o.options.length; i++) _foodRow(_replaced[i] ?? o.options[i], i, last: i == o.options.length - 1),
          if (o != null && !o.needsAllergies) ...[
            const Divider(height: 22, color: Color(0xB3B4BC8A)),
            _ownBlock(),
          ],
          const SizedBox(height: 8),
          Text(_t('nutrition.note'), textAlign: TextAlign.justify, style: const TextStyle(fontSize: 11, height: 1.8, color: SediSoft.muted)),
        ],
      ),
    );
  }

  Widget _foodRow(FoodRow f, int index, {required bool last}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0x8CB4BC8A)))),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _busy ? null : () => _logFood(f),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SediGlass.ink)),
                    Text(f.portionText(_d), style: const TextStyle(fontSize: 11, color: SediSoft.muted)),
                  ],
                ),
              ),
            ),
          ),
          Text('≈ ${_d('${f.kcal}')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: SediGlass.ink)),
          IconButton(
            tooltip: _t('nutrition.replace'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.swap_horiz_rounded, size: 20, color: Color(0xFF48551F)),
            onPressed: () => _replace(index),
          ),
        ],
      ),
    );
  }

  Widget _ownBlock() {
    final mine = _meals.myFoods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_t('nutrition.own.title'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
        if (mine.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(_t('nutrition.own.sub'), style: const TextStyle(fontSize: 11, color: SediSoft.muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final f in mine) _chip('${f.name} ≈ ${_d('${f.kcal}')}', onTap: _busy ? null : () => _logFood(f))],
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _field(_ownCtrl, _t('nutrition.own.hint'), keyboard: TextInputType.text)),
            const SizedBox(width: 8),
            SizedBox(width: 76, child: SediCapsuleButton(label: _t('nutrition.own.add'), primary: true, height: 38, onTap: _busy ? null : _addOwn)),
          ],
        ),
      ],
    );
  }

  Widget _weightCard() {
    return SediSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_t('nutrition.weight.title'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: SediGlass.inkDeep)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _field(_weightCtrl, _t('nutrition.weight.hint'), keyboard: const TextInputType.numberWithOptions(decimal: true), suffix: _t('nutrition.weight.unit'))),
              const SizedBox(width: 8),
              SizedBox(width: 84, child: SediCapsuleButton(label: _t('nutrition.weight.save'), primary: true, height: 38, onTap: _busy ? null : _saveWeight)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, {TextInputType? keyboard, String? suffix}) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: SediSoft.inset(999),
      alignment: Alignment.center,
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        style: const TextStyle(fontSize: 12.5, color: SediGlass.ink),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF6B7250)),
          suffixText: suffix,
          suffixStyle: const TextStyle(fontSize: 12, color: SediSoft.muted),
        ),
      ),
    );
  }

  Widget _chip(String text, {bool selected = false, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: selected ? SediSoft.primary() : SediSoft.chip(),
        child: Text(
          text,
          style: TextStyle(fontSize: 11.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: SediGlass.inkDeep),
        ),
      ),
    );
  }
}
