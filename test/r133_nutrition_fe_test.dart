import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_error.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/energy_account_dto.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

final _todayJson = {
  'energy': {'state': 'ok', 'goal_effective': 'maintain', 'low': 1600, 'high': 2000},
  'account': {
    'intake': {'eaten_kcal': 1200, 'left_to_low': 400, 'left_to_high': 800, 'status': 'below'},
    'burn': {'target_kcal': 300, 'done_kcal': 100, 'left_kcal': 200},
    'burn_options': [
      {'name': 'پیاده‌روی', 'minutes': 40},
    ],
  },
  'energy_line': 'بازهٔ امروز',
  'week': {'percent': 40},
  'path_stage': 2,
};

final _mealsJson = {
  'meals': [
    {
      'slot': 'breakfast',
      'kcal': 340,
      'items': [
        {'food': 'bread', 'name': 'نان', 'qty': 1, 'unit_label': 'تکه', 'kcal': 120},
        {'food': 'cheese', 'name': 'پنیر', 'qty': 1, 'unit_label': 'قاشق', 'kcal': 80},
      ],
    },
  ],
  'eaten_kcal': 340,
  'my_foods': [
    {'food': 'omelette', 'name': 'املت', 'qty': 1, 'unit_label': 'عدد', 'kcal': 240},
  ],
};

final _optionsJson = {
  'kcal': 400,
  'needs_allergies': false,
  'withheld': false,
  'options': [
    {'food': 'apple', 'name': 'سیب', 'qty': 1, 'unit_label': 'عدد', 'kcal': 95},
    {'food': 'yogurt_cucumber', 'name': 'ماست و خیار', 'qty': 1, 'unit_label': 'کاسه', 'kcal': 120},
  ],
};

class _FakeService extends LifestyleEnergyService {
  final Map<String, dynamic> today;
  final Map<String, dynamic> eat;
  final List<String> calls = [];
  String? mealError;

  _FakeService({Map<String, dynamic>? today, Map<String, dynamic>? eat})
      : today = today ?? _todayJson,
        eat = eat ?? _optionsJson;

  @override
  Future<ApiResponse<EnergyAccount>> fetchToday() async =>
      ApiResponse<EnergyAccount>(ok: true, data: EnergyAccount.fromJson(today));

  @override
  Future<ApiResponse<MealsView>> fetchMeals() async => ApiResponse<MealsView>(ok: true, data: MealsView.fromJson(_mealsJson));

  @override
  Future<ApiResponse<EatOptions>> fetchEatOptions({String? slot}) async {
    calls.add('options:$slot');
    return ApiResponse<EatOptions>(ok: true, data: EatOptions.fromJson(eat));
  }

  @override
  Future<ApiResponse<Object>> addMeal({String? text, List<FoodRow> items = const [], String? slot}) async {
    calls.add('meal:${items.isNotEmpty ? items.first.food : text}:$slot');
    if (mealError != null) {
      return ApiResponse<Object>(ok: false, error: ApiError(code: mealError!, message: mealError!), statusCode: 422);
    }
    return ApiResponse<Object>(ok: true, data: true);
  }

  @override
  Future<ApiResponse<Object>> saveWeight(double kg) async {
    calls.add('weight:$kg');
    return ApiResponse<Object>(ok: true, data: true);
  }
}

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  group('DTOs', () {
    test('energy account reads the range, the intake and the burn side', () {
      final a = EnergyAccount.fromJson(_todayJson);
      expect(a.hasRange, isTrue);
      expect(a.low, 1600);
      expect(a.leftToLow, 400);
      expect(a.status, 'below');
      expect(a.burnLeft, 200);
      expect(a.burnOptions.single.minutes, 40);
      expect(a.eatenFraction, closeTo(0.6, 1e-9));
      expect(a.burnFraction, closeTo(1 / 3, 1e-9));
    });

    test('odd, missing or withheld data never throws', () {
      expect(EnergyAccount.fromJson(null).state, 'needs');
      expect(EnergyAccount.fromJson('x').hasRange, isFalse);
      expect(EnergyAccount.fromJson({'energy': {'state': 'withheld'}}).withheld, isTrue);
      expect(MealsView.fromJson(<String, dynamic>{}).meals, isEmpty);
      expect(EatOptions.fromJson(null).options, isEmpty);
    });
  });
}
