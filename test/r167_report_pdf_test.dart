// R-148 / R-110 am.1: the PDF of a programme is made by the backend; the app downloads it and the USER shares it.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_client.dart';
import 'package:sedi_app/features/lifestyle/presentation/widgets/programme_pdf_export.dart';
import 'package:sedi_app/services/lifestyle/report_pdf_service.dart';

class _FakeApi extends ApiClient {
  _FakeApi(this.respond) : super(baseUrl: 'http://stub.test');

  final http.Response Function(String path, Map<String, String>? query) respond;
  String? lastPath;
  Map<String, String>? lastQuery;

  @override
  Future<http.Response> getHttpResponse(
    String path, {
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
  }) async {
    lastPath = path;
    lastQuery = queryParams;
    return respond(path, queryParams);
  }
}

final Uint8List _pdf = Uint8List.fromList(<int>[...ascii.encode('%PDF-1.4\n'), 1, 2, 3, 4, 5]);

ReportPdfService _service(_FakeApi api, List<String> delivered) =>
    ReportPdfService(apiClient: api, deliver: (bytes, name, origin) async => delivered.add('$name:${bytes.length}'));

void main() {
  test('a 200 with a PDF body is delivered to the share step; the query carries programme_id and the removed lines', () async {
    final api = _FakeApi((p, q) => http.Response.bytes(_pdf, 200));
    final delivered = <String>[];
    final outcome = await _service(api, delivered).exportProgramme('p1', exclude: ['a-1', 'b-2']);
    expect(outcome, ReportPdfOutcome.shared);
    expect(api.lastPath, '/status-report/pdf');
    expect(api.lastQuery, {'programme_id': 'p1', 'exclude': 'a-1,b-2'});
    expect(delivered.single.endsWith(':${_pdf.length}'), isTrue);
  });

  test('a status-report kind uses kind=…', () async {
    final api = _FakeApi((p, q) => http.Response.bytes(_pdf, 200));
    await _service(api, <String>[]).exportKind('nutrition');
    expect(api.lastQuery, {'kind': 'nutrition'});
  });

  test('409 = nothing recorded yet (empty); 5xx / non-PDF body / an exception = failed; nothing is delivered', () async {
    final delivered = <String>[];
    expect(await _service(_FakeApi((p, q) => http.Response('{}', 409)), delivered).exportProgramme('p1'), ReportPdfOutcome.empty);
    expect(await _service(_FakeApi((p, q) => http.Response('x', 503)), delivered).exportProgramme('p1'), ReportPdfOutcome.failed);
    expect(await _service(_FakeApi((p, q) => http.Response('{"ok":true}', 200)), delivered).exportProgramme('p1'), ReportPdfOutcome.failed);
    expect(await _service(_FakeApi((p, q) => throw Exception('offline')), delivered).exportProgramme('p1'), ReportPdfOutcome.failed);
    expect(delivered, isEmpty);
  });

  testWidgets('the button says it is preparing, and an honest message when the file is empty or fails', (tester) async {
    SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa);
    addTearDown(() => ReportPdfService.override = null);
    final gate = Completer<ReportPdfOutcome>();
    ReportPdfService.override = _Gated(gate);
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }))));
    final run = ProgrammePdfExport.run(ctx, 'p1');
    await tester.pump();
    expect(find.text(SediCopy.t('programme.export.preparing', 'fa')), findsOneWidget);
    gate.complete(ReportPdfOutcome.empty); // the file answers later: the result replaces the preparing message
    await run;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(SediCopy.t('programme.export.preparing', 'fa')), findsNothing);
    expect(find.text(SediCopy.t('programme.export.empty', 'fa')), findsOneWidget);
  });

  test('the three export texts exist in three languages', () {
    for (final k in ['programme.export.preparing', 'programme.export.empty', 'programme.export.failed']) {
      for (final lang in ['fa', 'ar', 'en']) {
        expect(SediCopy.t(k, lang).trim(), isNotEmpty, reason: '$k/$lang');
      }
    }
  });
}

/// The backend answers only when the test lets it - so the «preparing» message is really on screen first.
class _Gated extends ReportPdfService {
  _Gated(this.gate);
  final Completer<ReportPdfOutcome> gate;

  @override
  Future<ReportPdfOutcome> exportProgramme(String programmeId, {List<String> exclude = const <String>[], Rect? shareOrigin}) => gate.future;
}
