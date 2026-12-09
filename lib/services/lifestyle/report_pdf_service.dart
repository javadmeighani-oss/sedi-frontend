import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/network/api_client.dart';

/// R-110 am.1 / R-148: what happened when the user asked for the PDF file of a programme (or of a status report).
enum ReportPdfOutcome { shared, empty, failed }

/// The PDF file is made by the backend (`GET /status-report/pdf`, same data and consent gate as the report); the app only downloads it into a
/// temporary file and opens the system share sheet - the USER sends it (Sedi never sends it anywhere, R-110).
class ReportPdfService {
  final ApiClient _api;
  final Future<void> Function(Uint8List bytes, String fileName) _deliver;

  ReportPdfService({ApiClient? apiClient, Future<void> Function(Uint8List bytes, String fileName)? deliver})
      : _api = apiClient ?? ApiClient(),
        _deliver = deliver ?? _shareFile;

  /// Test seam: widget tests put a fake here so no network / share sheet is touched.
  @visibleForTesting
  static ReportPdfService? override;

  static ReportPdfService get instance => override ?? ReportPdfService();

  /// The PDF of ONE programme (its plan, how to do it, its own progress).
  Future<ReportPdfOutcome> exportProgramme(String programmeId, {List<String> exclude = const <String>[]}) =>
      _export(<String, String>{'programme_id': programmeId}, exclude);

  /// The PDF of a status-report [kind] (health_status | doctor_visit | nutrition | lifestyle | exercise_plan).
  Future<ReportPdfOutcome> exportKind(String kind, {List<String> exclude = const <String>[]}) =>
      _export(<String, String>{'kind': kind}, exclude);

  Future<ReportPdfOutcome> _export(Map<String, String> query, List<String> exclude) async {
    try {
      final params = <String, String>{...query, if (exclude.isNotEmpty) 'exclude': exclude.join(',')};
      final response = await _api.getHttpResponse(
        '/status-report/pdf',
        queryParams: params,
        extraHeaders: const <String, String>{'Accept': 'application/pdf'},
      );
      if (response.statusCode == 409) return ReportPdfOutcome.empty;
      final bytes = response.bodyBytes;
      if (response.statusCode != 200 || !_looksLikePdf(bytes)) return ReportPdfOutcome.failed;
      await _deliver(bytes, 'sedi-report-${DateTime.now().millisecondsSinceEpoch}.pdf');
      return ReportPdfOutcome.shared;
    } catch (e) {
      if (kDebugMode) debugPrint('[ReportPdfService] export failed: $e');
      return ReportPdfOutcome.failed;
    }
  }

  static bool _looksLikePdf(Uint8List b) => b.length > 8 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46; // "%PDF"

  static Future<void> _shareFile(Uint8List bytes, String fileName) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(<XFile>[XFile(file.path, mimeType: 'application/pdf')]);
  }
}
