/// R-138 plans / usage DTOs (backend `GET /plans` and `GET /plans/usage`). Tolerant parsing: a missing or odd field
/// never throws, it falls back to a safe default so the page still paints.
class PlanInfo {
  final String id;
  final String name;

  /// `null` = no daily cap (Pro).
  final int? dailyLimit;
  final bool unlimited;

  /// Prices are blank until Javad sets them (R-138): an empty map means «price coming soon».
  final Map<String, dynamic> priceRial;

  const PlanInfo({
    required this.id,
    required this.name,
    required this.dailyLimit,
    required this.unlimited,
    required this.priceRial,
  });

  bool get hasPrice => priceRial.isNotEmpty;

  factory PlanInfo.fromJson(Map<String, dynamic> json) {
    final limit = json['daily_limit'];
    final price = json['price_rial'];
    return PlanInfo(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? json['id'] ?? ''}',
      dailyLimit: limit is num ? limit.toInt() : null,
      unlimited: json['unlimited'] == true || limit == null,
      priceRial: price is Map ? Map<String, dynamic>.from(price) : const <String, dynamic>{},
    );
  }
}

class PlansCatalog {
  final List<PlanInfo> plans;
  final List<String> freeKinds;

  const PlansCatalog({required this.plans, required this.freeKinds});

  PlanInfo? byId(String id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  factory PlansCatalog.fromJson(Object? data) {
    final map = data is Map ? data : const <String, dynamic>{};
    final raw = map['plans'];
    final free = map['free_kinds'];
    return PlansCatalog(
      plans: [
        if (raw is List)
          for (final e in raw)
            if (e is Map) PlanInfo.fromJson(Map<String, dynamic>.from(e)),
      ],
      freeKinds: [
        if (free is List) for (final e in free) '$e',
      ],
    );
  }
}

class UsageView {
  final String plan;
  final String planName;
  final int? dailyLimit;
  final bool unlimited;
  final int usedToday;
  final int? remainingToday;
  final int usedThisMonth;
  final bool meteringOn;
  final bool enforcementOn;

  const UsageView({
    required this.plan,
    required this.planName,
    required this.dailyLimit,
    required this.unlimited,
    required this.usedToday,
    required this.remainingToday,
    required this.usedThisMonth,
    required this.meteringOn,
    required this.enforcementOn,
  });

  /// 0..1 share of today's allowance already used (0 when there is no cap).
  double get usedFraction {
    final limit = dailyLimit;
    if (limit == null || limit <= 0) return 0;
    return (usedToday / limit).clamp(0.0, 1.0).toDouble();
  }

  factory UsageView.fromJson(Object? data) {
    final m = data is Map ? data : const <String, dynamic>{};
    int asInt(Object? v) => v is num ? v.toInt() : 0;
    final limit = m['daily_limit'];
    final remaining = m['remaining_today'];
    return UsageView(
      plan: '${m['plan'] ?? 'free'}',
      planName: '${m['plan_name'] ?? m['plan'] ?? ''}',
      dailyLimit: limit is num ? limit.toInt() : null,
      unlimited: m['unlimited'] == true || limit == null,
      usedToday: asInt(m['used_today']),
      remainingToday: remaining is num ? remaining.toInt() : null,
      usedThisMonth: asInt(m['used_this_month']),
      meteringOn: m['metering_on'] == true,
      enforcementOn: m['enforcement_on'] == true,
    );
  }
}
