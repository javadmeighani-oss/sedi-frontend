import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../services/lifestyle/report_pdf_service.dart';

/// R-148 / R-110 am.1: the «PDF export» button of a programme (the detail page and the chart page share it): says it is preparing, then the system share
/// sheet opens with the file; an honest short message when there is nothing to put in the file or the file could not be made.
class ProgrammePdfExport {
  const ProgrammePdfExport._();

  static Future<void> run(BuildContext context, String programmeId) async {
    final lang = SediLocaleController.instance.languageCode;
    final messenger = ScaffoldMessenger.maybeOf(context);
    void say(String key) {
      messenger?.removeCurrentSnackBar(); // the result replaces «preparing» at once
      messenger?.showSnackBar(SnackBar(content: Text(SediCopy.t(key, lang)), duration: const Duration(seconds: 2)));
    }

    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null; // iPad share popover anchor
    say('programme.export.preparing');
    final outcome = await ReportPdfService.instance.exportProgramme(programmeId, shareOrigin: origin);
    if (outcome == ReportPdfOutcome.empty) say('programme.export.empty');
    if (outcome == ReportPdfOutcome.failed) say('programme.export.failed');
  }
}
