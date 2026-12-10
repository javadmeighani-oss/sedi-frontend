import 'package:flutter/material.dart';

import '../../../../core/memory/memory_attachment.dart';
import '../../../../core/theme/app_theme.dart';
import '../gate3_localization.dart';
import '../gate3_memory_l10n.dart';

/// R-171 D2: a read lab sheet as a card made for easy reading (large type, one row per out-of-range value with a clear
/// High / Low chip and one plain sentence about the test, trends against the user's own earlier results, then the notes).
/// Documents that are not a lab sheet keep the plain analysis text (drawn in the same larger type).
class Gate3DocumentCard extends StatelessWidget {
  const Gate3DocumentCard({super.key, required this.analysis, required this.analysisText, required this.l10n});

  final DocumentAnalysis? analysis;
  final String analysisText;
  final Gate3Localization l10n;

  static const double _body = 16;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    if (a != null && a.isPackCard) return _packCard(a.pack!);
    if (a != null && a.isRxCard) return _rxCard(a);
    if (a == null || !a.isLabCard) {
      if (analysisText.trim().isEmpty) return const SizedBox.shrink();
      return Text(
        analysisText.trim(),
        style: const TextStyle(fontSize: _body, height: 1.55, color: AppTheme.textPrimary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(a.head, style: const TextStyle(fontSize: _body, height: 1.55, color: AppTheme.textPrimary)),
        if (a.flagged.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.docOutOfRange,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          for (final f in a.flagged) _flagRow(f),
        ],
        if (a.trends.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.docTrendTitle,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          for (final t in a.trends) _trendRow(t),
        ],
        for (final n in a.notes) ...[
          const SizedBox(height: 10),
          Text(n, style: const TextStyle(fontSize: 15, height: 1.5, color: AppTheme.textPrimary)),
        ],
      ],
    );
  }

  /// R-172: a photographed medicine pack - the name, the printed facts, one short introduction, then the one question about the user's purpose.
  Widget _packCard(DocPack p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.4, color: AppTheme.textPrimary)),
        if (p.facts.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(p.facts, style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary)),
        ],
        if (p.intro.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(p.intro, style: const TextStyle(fontSize: _body, height: 1.55, color: AppTheme.textPrimary)),
        ],
        if (p.question.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(p.question, style: const TextStyle(fontSize: _body, fontWeight: FontWeight.w700, height: 1.55, color: AppTheme.textPrimary)),
        ],
      ],
    );
  }

  Widget _rxCard(DocumentAnalysis a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.docRxTitle,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < a.meds.length; i++) _medRow(a.meds[i], i),
        for (var i = 0; i < a.alerts.length; i++) _alertRow(a.alerts[i], i),
        for (final n in a.notes) ...[
          const SizedBox(height: 10),
          Text(n, style: const TextStyle(fontSize: 15, height: 1.5, color: AppTheme.textPrimary)),
        ],
      ],
    );
  }

  Widget _medRow(DocMed m, int index) {
    return Container(
      key: ValueKey('docmed_$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.textSecondary.withOpacity(0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  m.name,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
              ),
              if (m.tracked)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.pistachioGreen.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    l10n.docRxTracked,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                ),
            ],
          ),
          if (m.detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(m.detail, style: const TextStyle(fontSize: 15, height: 1.45, color: AppTheme.textSecondary)),
          ],
        ],
      ),
    );
  }

  Widget _alertRow(DocAlert al, int index) {
    return Container(
      key: ValueKey('docalert_$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.dangerRed.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dangerRed.withOpacity(0.45), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 22, color: AppTheme.dangerRed),
          const SizedBox(width: 8),
          Expanded(child: Text(al.text, style: const TextStyle(fontSize: 15, height: 1.45, color: AppTheme.textPrimary))),
        ],
      ),
    );
  }

  Widget _flagRow(DocFlag f) {
    final color = f.isHigh ? AppTheme.dangerRed : const Color(0xFF1565C0);
    return Container(
      key: ValueKey('docflag_${f.name}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.45), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  f.name,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                child: Text(
                  f.isHigh ? l10n.docDirHigh : l10n.docDirLow,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${f.value} ${f.unit}'.trim(),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
          ),
          if (f.what != null) ...[
            const SizedBox(height: 4),
            Text(f.what!, style: const TextStyle(fontSize: 14, height: 1.45, color: AppTheme.textSecondary)),
          ],
        ],
      ),
    );
  }

  Widget _trendRow(DocTrend t) {
    final icon = t.direction == 'up'
        ? Icons.trending_up_rounded
        : (t.direction == 'down' ? Icons.trending_down_rounded : Icons.trending_flat_rounded);
    return Padding(
      key: ValueKey('doctrend_${t.name}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppTheme.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${t.name}: ${t.prev} \u2192 ${t.cur} ${t.unit} (${l10n.docTrendWord(t.direction)})'.replaceAll('  ', ' '),
              style: const TextStyle(fontSize: 15, height: 1.4, color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
