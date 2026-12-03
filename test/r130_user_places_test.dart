import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sedi_app/core/places/user_places_service.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_localization.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/user_places_card.dart';

class _FakeService implements UserPlacesService {
  final Map<String, UserPlace> store = {};
  PlaceSaveResult saveResult = PlaceSaveResult.saved;
  final List<List<Object?>> saves = [];

  bool failList = false;

  @override
  Future<List<UserPlace>?> list() async => failList ? null : store.values.toList();

  @override
  Future<PlaceSaveResult> save(String label, double lat, double lon, double? accuracyM) async {
    saves.add([label, lat, lon, accuracyM]);
    if (saveResult == PlaceSaveResult.saved) store[label] = UserPlace(label: label);
    return saveResult;
  }

  @override
  Future<bool> remove(String label) async => store.remove(label) != null;
}

Widget _host(Gate3Localization l10n, _FakeService svc, PlaceLocator loc) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: UserPlacesCard(l10n: l10n, service: svc, locator: loc))),
    );

String _status(WidgetTester t, String label) => (t.widget(find.byKey(Key('place_status_$label'))) as Text).data!;

void main() {
  test('parser keeps only home / work and never needs coordinates', () {
    final out = parseUserPlaces({
      'places': [
        {'label': 'home', 'set_at': '2026-12-04T09:00:00+00:00', 'accuracy_m': 12.3},
        {'label': 'garden'},
        {'label': 'work'},
        'x',
      ],
      'max_accuracy_m': 100.0,
    });
    expect(out.map((p) => p.label), ['home', 'work']);
    expect(out.first.accuracyM, 12.3);
    expect(parseUserPlaces(null), isEmpty);
    expect(parseUserPlaces({'places': 'nope'}), isEmpty);
  });

  test('HTTP statuses map to the right save result', () {
    expect(placeResultForStatus(true, 200), PlaceSaveResult.saved);
    expect(placeResultForStatus(false, 403), PlaceSaveResult.consentRequired);
    expect(placeResultForStatus(false, 422), PlaceSaveResult.accuracyTooLow);
    expect(placeResultForStatus(false, 500), PlaceSaveResult.failed);
    expect(kPlaceMaxAccuracyM, 100.0);
  });

  test('every places string exists in fa / ar / en and the brand-free copy is non-empty', () {
    for (final lang in ['fa', 'ar', 'en']) {
      final l = Gate3Localization(lang);
      for (final s in [
        l.placesTitle, l.placesHint, l.placeName('home'), l.placeName('work'), l.placeSet, l.placeNotSet,
        l.placeSetHere, l.placeReplaceHere, l.placeDelete, l.placeLocating, l.placeSavedOk, l.placeDeleted,
        l.placePermissionDenied, l.placeServiceOff, l.placeAccuracyLow, l.placeAccuracyLowAt(80), l.placeConsentNeeded, l.placeFailed,
      ]) {
        expect(s.trim(), isNotEmpty);
      }
    }
    expect(Gate3Localization('fa').placeName('home'), 'خانه');
  });

  testWidgets('a good fix is sent once and the card shows «saved» without any coordinates', (tester) async {
    final svc = _FakeService();
    final l10n = Gate3Localization('en');
    await tester.pumpWidget(_host(l10n, svc, () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.73012, lon: 51.53011, accuracyM: 9.0)));
    await tester.pumpAndSettle();
    expect(_status(tester, 'home'), l10n.placeNotSet);
    await tester.tap(find.byKey(const Key('place_set_home')));
    await tester.pumpAndSettle();
    expect(svc.saves, isEmpty); // nothing is saved before the user confirms
    expect(find.byKey(const Key('place_confirm_dialog')), findsOneWidget);
    expect(find.textContaining('35.7'), findsNothing); // the point is never shown as text
    await tester.tap(find.byKey(const Key('place_confirm_ok')));
    await tester.pumpAndSettle();
    expect(svc.saves, [['home', 35.73012, 51.53011, 9.0]]);
    expect(_status(tester, 'home'), l10n.placeSet);
    expect(_status(tester, 'work'), l10n.placeNotSet);
    expect(find.text(l10n.placeSavedOk), findsOneWidget);
    expect(find.textContaining('35.7'), findsNothing);
  });

  testWidgets('a fix worse than 100 m is NOT sent: the user is asked to try again', (tester) async {
    final svc = _FakeService();
    final l10n = Gate3Localization('fa');
    await tester.pumpWidget(_host(l10n, svc, () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.7, lon: 51.5, accuracyM: 120.0)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_set_work')));
    await tester.pumpAndSettle();
    expect(svc.saves, isEmpty);
    expect(find.text(l10n.placeAccuracyLowAt(120)), findsOneWidget);
    expect(find.textContaining('120'), findsOneWidget);
    expect(_status(tester, 'work'), l10n.placeNotSet);
  });

  testWidgets('permission denied and GPS off are explained, nothing is sent', (tester) async {
    final svc = _FakeService();
    final l10n = Gate3Localization('ar');
    var status = PlaceFixStatus.permissionDenied;
    await tester.pumpWidget(_host(l10n, svc, () async => PlaceFix(status)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_set_home')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.placePermissionDenied), findsOneWidget);
    status = PlaceFixStatus.serviceOff;
    await tester.tap(find.byKey(const Key('place_set_home')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.placeServiceOff), findsOneWidget);
    expect(svc.saves, isEmpty);
  });

  testWidgets('a server refusal for memory consent is explained', (tester) async {
    final svc = _FakeService()..saveResult = PlaceSaveResult.consentRequired;
    final l10n = Gate3Localization('en');
    await tester.pumpWidget(_host(l10n, svc, () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.7, lon: 51.5, accuracyM: 5.0)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_set_home')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_confirm_ok')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.placeConsentNeeded), findsOneWidget);
    expect(_status(tester, 'home'), l10n.placeNotSet);
  });

  testWidgets('a saved place can be replaced or deleted', (tester) async {
    final svc = _FakeService()..store['home'] = const UserPlace(label: 'home');
    final l10n = Gate3Localization('en');
    await tester.pumpWidget(_host(l10n, svc, () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.7, lon: 51.5, accuracyM: 5.0)));
    await tester.pumpAndSettle();
    expect(_status(tester, 'home'), l10n.placeSet);
    expect(find.text(l10n.placeReplaceHere), findsOneWidget);
    await tester.tap(find.byKey(const Key('place_delete_home')));
    await tester.pumpAndSettle();
    expect(_status(tester, 'home'), l10n.placeNotSet);
    expect(find.text(l10n.placeDeleted), findsOneWidget);
  });

  testWidgets('a failed reload keeps the saved places visible (Codex P2)', (tester) async {
    final svc = _FakeService()..store['home'] = const UserPlace(label: 'home');
    final l10n = Gate3Localization('en');
    await tester.pumpWidget(_host(l10n, svc, () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.7, lon: 51.5, accuracyM: 5.0)));
    await tester.pumpAndSettle();
    expect(_status(tester, 'home'), l10n.placeSet);
    svc.failList = true; // the next refresh (after a save) fails
    await tester.tap(find.byKey(const Key('place_set_work')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_confirm_ok')));
    await tester.pumpAndSettle();
    expect(_status(tester, 'home'), l10n.placeSet);
    expect(find.byKey(const Key('place_delete_home')), findsOneWidget);
  });

  testWidgets('cancelling the confirmation saves nothing; the map button hands the point to the map app (Javad 2026-12-04)', (tester) async {
    final svc = _FakeService();
    final l10n = Gate3Localization('fa');
    final opened = <List<double>>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: UserPlacesCard(
            l10n: l10n,
            service: svc,
            locator: () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.7, lon: 51.5, accuracyM: 7.0),
            mapOpener: (lat, lon) async => opened.add([lat, lon]),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_set_home')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_confirm_map')));
    await tester.pumpAndSettle();
    expect(opened, [[35.7, 51.5]]);
    expect(find.byKey(const Key('place_confirm_dialog')), findsOneWidget); // still waiting for the user's decision
    await tester.tap(find.byKey(const Key('place_confirm_cancel')));
    await tester.pumpAndSettle();
    expect(svc.saves, isEmpty);
    expect(_status(tester, 'home'), l10n.placeNotSet);
    expect(find.text(l10n.placeCancelled), findsOneWidget);
  });

  test('the change button says «change address» in all three languages', () {
    expect(Gate3Localization('fa').placeReplaceHere, 'تغییر آدرس');
    expect(Gate3Localization('en').placeReplaceHere, 'Change address');
    expect(Gate3Localization('ar').placeReplaceHere, 'تغيير العنوان');
    for (final lang in ['fa', 'ar', 'en']) {
      final l = Gate3Localization(lang);
      for (final t in [l.placeConfirmTitle('home'), l.placeConfirmTitle('work'), l.placeConfirmBody(9), l.placeShowOnMap, l.placeConfirm, l.placeCancel, l.placeCancelled]) {
        expect(t.trim(), isNotEmpty);
      }
    }
  });

  testWidgets('a fix of 80 m is accepted now (limit 100 m, Javad 2026-12-04)', (tester) async {
    final svc = _FakeService();
    final l10n = Gate3Localization('fa');
    await tester.pumpWidget(_host(l10n, svc, () async => const PlaceFix(PlaceFixStatus.ok, lat: 35.7, lon: 51.5, accuracyM: 80.0)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_set_home')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place_confirm_ok')));
    await tester.pumpAndSettle();
    expect(svc.saves, [['home', 35.7, 51.5, 80.0]]);
  });
}
