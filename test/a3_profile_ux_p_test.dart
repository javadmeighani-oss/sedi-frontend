import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Profile groups user info into a white card without new editable fields',
      () {
    final src = _read(
      'lib/features/gate3_interactive/presentation/pages/gate3_profile_page.dart',
    );
    expect(src.contains('A3DestinationSurface.canvas'), isTrue);
    expect(src.contains('A3DestinationCard'), isTrue);
    expect(src.contains('userInformationSection'), isTrue);
    expect(src.contains('userSummarySection'), isTrue);
    expect(src.contains('AuthHelper.performLogout'), isTrue);
    expect(src.contains('_phoneCard'), isTrue);
    expect(src.contains('TextDirection.ltr'), isTrue);
    expect(src.contains('A2PhoneE164'), isTrue);
    expect(src.contains('OtpInputHelper'), isTrue); // pilot V1: one code field, same digit rules
    expect(src.contains('/auth/me/profile-summary'), isTrue);
    expect(src.contains('fetchMe'), isTrue);
    expect(src.contains('requestPhoneChangeOtp'), isTrue);
    expect(src.contains('verifyPhoneChangeOtp'), isTrue);
    expect(src.contains('canonicalProfileSummaryText'), isTrue);

    // R-150: the profile is a mosaic - every section is one tile of the registry; the phone row lives in the details section; logout stays last.
    final tilesIdx = src.indexOf('List<ProfileTileSpec> _tiles(');
    final infoIdx = src.indexOf('userInformationSection', tilesIdx);
    final phoneCallIdx = src.indexOf('_phoneCard(l10n)');
    final logoutCallIdx =
        src.indexOf('AuthHelper.performLogout(context: context)');
    expect(tilesIdx, greaterThan(0));
    expect(infoIdx, greaterThan(tilesIdx));
    for (final id in ['details', 'plan', 'summary', 'memory', 'places', 'privacy']) {
      expect(src.contains("id: '$id'"), isTrue, reason: 'tile $id');
    }
    expect(src.contains('ProfileTileGrid(tiles: _tiles(l10n))'), isTrue);
    expect(phoneCallIdx, greaterThan(tilesIdx));
    expect(logoutCallIdx, greaterThan(phoneCallIdx));
  });
}
