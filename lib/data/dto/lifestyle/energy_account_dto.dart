/// R-133 am.10 / FE-L1: the app's read models of the daily energy account («حساب امروز»).
/// Parsing is tolerant: a missing or odd field never throws (the page then shows what it has, or nothing).

int? _int(Object? v) => v is num ? v.round() : (v is String ? int.tryParse(v) : null);

String _str(Object? v) => v is String ? v : '';

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

/// One food line: a key, its name in the user's language, a portion with a unit word, and approximate kcal.
class FoodRow {
  final String food;
  final String name;
  final double qty;
  final String unitLabel;
  final int kcal;

  const FoodRow({required this.food, required this.name, required this.qty, required this.unitLabel, required this.kcal});

  factory FoodRow.fromJson(Map<String, dynamic> j) => FoodRow(
        food: _str(j['food']),
        name: _str(j['name']),
        qty: j['qty'] is num ? (j['qty'] as num).toDouble() : 1.0,
        unitLabel: _str(j['unit_label']),
        kcal: _int(j['kcal']) ?? 0,
      );

  /// «۱ کاسه» / «۲ عدد» - the portion text.
  String portionText(String Function(String) digits) {
    final q = qty == qty.roundToDouble() ? qty.round().toString() : qty.toStringAsFixed(1);
    return digits('$q $unitLabel').trim();
  }
}

/// One reported meal of today with its foods.
class MealRow {
  final String? slot;
  final int kcal;
  final List<FoodRow> items;

  const MealRow({required this.slot, required this.kcal, required this.items});

  factory MealRow.fromJson(Map<String, dynamic> j) => MealRow(
        slot: j['slot'] is String ? j['slot'] as String : null,
        kcal: _int(j['kcal']) ?? 0,
        items: _list(j['items']).map(FoodRow.fromJson).where((f) => f.food.isNotEmpty).toList(),
      );
}

/// `GET /lifestyle/meals`: today's meals and the foods the user eats most.
class MealsView {
  final List<MealRow> meals;
  final int? eatenKcal;
  final List<FoodRow> myFoods;

  const MealsView({this.meals = const [], this.eatenKcal, this.myFoods = const []});

  factory MealsView.fromJson(Object? json) {
    final j = _map(json);
    return MealsView(
      meals: _list(j['meals']).map(MealRow.fromJson).toList(),
      eatenKcal: _int(j['eaten_kcal']),
      myFoods: _list(j['my_foods']).map(FoodRow.fromJson).where((f) => f.food.isNotEmpty).toList(),
    );
  }
}

/// `GET /lifestyle/eat-options`: real foods for the open kcal (or `needsAllergies` = Sedi must ask first, in chat).
class EatOptions {
  final int? kcal;
  final bool needsAllergies;
  final bool withheld;
  final List<FoodRow> options;

  const EatOptions({this.kcal, this.needsAllergies = false, this.withheld = false, this.options = const []});

  factory EatOptions.fromJson(Object? json) {
    final j = _map(json);
    return EatOptions(
      kcal: _int(j['kcal']),
      needsAllergies: j['needs_allergies'] == true,
      withheld: j['withheld'] == true,
      options: _list(j['options']).map(FoodRow.fromJson).where((f) => f.food.isNotEmpty).toList(),
    );
  }
}

/// A «how to burn it» option (activity + minutes).
class BurnOption {
  final String activity;
  final String name;
  final int minutes;

  const BurnOption({this.activity = '', required this.name, required this.minutes});
}

/// The part of `GET /lifestyle/today` the nutrition and exercise pages read: the daily energy account.
/// [state]: `ok` (a range exists), `needs` (Sedi still needs facts - asked in chat), `withheld` (no figure at all, R-133 guard).
class EnergyAccount {
  final String state;
  final String goal;
  final int? low;
  final int? high;
  final int? eatenKcal;
  final int? leftToLow;
  final int? leftToHigh;
  final String? status; // below | within | over
  final int? burnTarget;
  final int? burnDone;
  final int? burnLeft;
  final List<BurnOption> burnOptions;
  final String line;
  final String coach;
  final int weekPercent;
  final int pathStage;
  final String pathStageName;

  const EnergyAccount({
    this.state = 'needs',
    this.goal = 'maintain',
    this.low,
    this.high,
    this.eatenKcal,
    this.leftToLow,
    this.leftToHigh,
    this.status,
    this.burnTarget,
    this.burnDone,
    this.burnLeft,
    this.burnOptions = const [],
    this.line = '',
    this.coach = '',
    this.weekPercent = 0,
    this.pathStage = 0,
    this.pathStageName = '',
  });

  bool get hasRange => state == 'ok' && low != null && high != null;
  bool get withheld => state == 'withheld';

  /// 0..1 of today's intake range already eaten (against the top of the range).
  double get eatenFraction {
    final h = high;
    if (h == null || h <= 0) return 0;
    return ((eatenKcal ?? 0) / h).clamp(0.0, 1.0);
  }

  /// 0..1 of today's burn target already done.
  double get burnFraction {
    final t = burnTarget;
    if (t == null || t <= 0) return 0;
    return ((burnDone ?? 0) / t).clamp(0.0, 1.0);
  }

  factory EnergyAccount.fromJson(Object? json) {
    final j = _map(json);
    final energy = _map(j['energy']);
    final account = _map(j['account']);
    final intake = _map(account['intake']);
    final burn = _map(account['burn']);
    final week = _map(j['week']);
    return EnergyAccount(
      state: _str(energy['state']).isEmpty ? 'needs' : _str(energy['state']),
      goal: _str(energy['goal_effective']).isEmpty ? 'maintain' : _str(energy['goal_effective']),
      low: _int(energy['low']),
      high: _int(energy['high']),
      eatenKcal: _int(intake['eaten_kcal']),
      leftToLow: _int(intake['left_to_low']),
      leftToHigh: _int(intake['left_to_high']),
      status: intake['status'] is String ? intake['status'] as String : null,
      burnTarget: _int(burn['target_kcal']),
      burnDone: _int(burn['done_kcal']),
      burnLeft: _int(burn['left_kcal']),
      burnOptions: _list(account['burn_options'])
          .map((o) => BurnOption(activity: _str(o['activity']), name: _str(o['name']), minutes: _int(o['minutes']) ?? 0))
          .where((o) => o.name.isNotEmpty && o.minutes > 0)
          .toList(),
      line: _str(j['energy_line']),
      coach: _str(j['coach']),
      weekPercent: _int(week['percent']) ?? 0,
      pathStage: _int(j['path_stage']) ?? 0,
      pathStageName: _str(j['path_stage_name']),
    );
  }
}

/// One bucket of the change chart (a day, or a week for long ranges).
class ProgressPoint {
  final String day;
  final int burnKcal;
  final int minutes;
  final double? weightKg;
  final double? energyAvg;

  const ProgressPoint({required this.day, this.burnKcal = 0, this.minutes = 0, this.weightKg, this.energyAvg});
}

double? _dbl(Object? v) => v is num ? v.toDouble() : null;

/// `GET /lifestyle/progress`: the lifelong ledger read as a chart (activity energy, minutes, weight, energy level).
class ProgressView {
  final int days;
  final int step;
  final List<ProgressPoint> points;
  final int burnKcal;
  final int activeDays;
  final double? weightChangeKg;
  final double? energyAvg;

  const ProgressView({
    this.days = 30,
    this.step = 1,
    this.points = const [],
    this.burnKcal = 0,
    this.activeDays = 0,
    this.weightChangeKg,
    this.energyAvg,
  });

  bool get hasData => points.any((p) => p.burnKcal > 0 || p.weightKg != null || p.energyAvg != null);

  /// Average activity energy per day over the whole range.
  int get avgBurnPerDay => days <= 0 ? 0 : (burnKcal / days).round();

  factory ProgressView.fromJson(Object? json) {
    final j = _map(json);
    final summary = _map(j['summary']);
    final points = _list(j['points'])
        .map((p) => ProgressPoint(
              day: _str(p['day']),
              burnKcal: _int(p['burn_kcal']) ?? 0,
              minutes: _int(p['minutes']) ?? 0,
              weightKg: _dbl(p['weight_known_kg']) ?? _dbl(p['weight_kg']),
              energyAvg: _dbl(p['energy_avg']),
            ))
        .toList();
    final withEnergy = points.map((p) => p.energyAvg).whereType<double>().toList();
    return ProgressView(
      days: _int(j['days']) ?? 30,
      step: _int(j['step']) ?? 1,
      points: points,
      burnKcal: _int(summary['burn_kcal']) ?? 0,
      activeDays: _int(summary['active_days']) ?? 0,
      weightChangeKg: _dbl(summary['weight_change_kg']),
      energyAvg: withEnergy.isEmpty ? null : withEnergy.reduce((a, b) => a + b) / withEnergy.length,
    );
  }
}
