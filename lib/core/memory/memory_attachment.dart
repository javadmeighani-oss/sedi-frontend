/// One document / image / voice note the user gave Sedi from the chat box (R-021 / M4). Mirrors the backend metadata.
class MemoryAttachment {
  const MemoryAttachment({
    required this.id,
    required this.kind,
    required this.status,
    this.filename,
    this.summary,
    this.transcript,
    this.findings,
    this.analysisText,
    this.analysis,
    this.nextVisitDate,
    this.nextVisitTime,
    this.confirmed = false,
  });

  final int id;

  /// image | document | audio
  final String kind;

  /// stored | processing | ready | failed | confirmed
  final String status;
  final String? filename;
  final String? summary;
  final String? transcript;
  final Map<String, dynamic>? findings;

  /// R-074 step 4: the backend's plain-words analysis of a read document (flags as printed, trends vs earlier documents).
  final String? analysisText;

  /// R-171 D2: the structured part of the analysis (lab card: head, out-of-range rows, trends, notes; imaging kind).
  final DocumentAnalysis? analysis;

  /// R-074 step 3b: the next appointment printed on the document (YYYY-MM-DD) and its time (HH:MM, may be empty).
  final String? nextVisitDate;
  final String? nextVisitTime;
  final bool confirmed;

  bool get isAudio => kind == 'audio';

  static MemoryAttachment? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final id = m['id'];
    if (id is! int) return null;
    final f = m['findings'];
    String? visitDate;
    String? visitTime;
    final analysis = m['analysis'];
    if (analysis is Map && analysis['suggestions'] is List) {
      for (final s in (analysis['suggestions'] as List)) {
        if (s is Map && s['kind'] == 'next_visit') {
          visitDate = s['date']?.toString();
          visitTime = s['time']?.toString();
        }
      }
    }
    return MemoryAttachment(
      id: id,
      kind: (m['kind'] ?? '').toString(),
      status: (m['status'] ?? '').toString(),
      filename: m['filename']?.toString(),
      summary: m['summary']?.toString(),
      transcript: m['transcript']?.toString(),
      findings: f is Map ? Map<String, dynamic>.from(f) : null,
      analysisText: m['analysis'] is Map ? (m['analysis'] as Map)['text']?.toString() : null,
      analysis: DocumentAnalysis.tryParse(m['analysis']),
      nextVisitDate: (visitDate != null && visitDate.isNotEmpty) ? visitDate : null,
      nextVisitTime: (visitTime != null && visitTime.isNotEmpty) ? visitTime : null,
      confirmed: m['confirmed'] == true,
    );
  }
}

/// One value the document itself marked out of range, with the plain sentence about what the test is (known tests only).
class DocFlag {
  const DocFlag({required this.name, required this.value, required this.unit, required this.flag, this.what});
  final String name;
  final String value;
  final String unit;

  /// low | high
  final String flag;
  final String? what;
  bool get isHigh => flag == 'high';
}

/// One test compared with the user's own earlier document.
class DocTrend {
  const DocTrend({required this.name, required this.prev, required this.cur, required this.unit, required this.direction});
  final String name;
  final String prev;
  final String cur;
  final String unit;

  /// up | down | same
  final String direction;
}

/// R-171 D2: the backend's structured, plain-words reading of a document. Everything is optional; garbage never crashes.
class DocumentAnalysis {
  const DocumentAnalysis({
    this.head = '',
    this.flagged = const [],
    this.trends = const [],
    this.notes = const [],
    this.modality = '',
  });
  final String head;
  final List<DocFlag> flagged;
  final List<DocTrend> trends;
  final List<String> notes;
  final String modality;

  /// true when the lab card can be drawn (a head line plus at least one row).
  bool get isLabCard => head.isNotEmpty && (flagged.isNotEmpty || trends.isNotEmpty);

  static DocumentAnalysis? tryParse(Object? raw) {
    if (raw is! Map) return null;
    String s(Object? v) => (v ?? '').toString();
    final flagged = <DocFlag>[];
    final rawFlagged = raw['flagged'];
    if (rawFlagged is List) {
      for (final f in rawFlagged.take(12)) {
        if (f is Map && s(f['name']).isNotEmpty && (f['flag'] == 'low' || f['flag'] == 'high')) {
          final what = s(f['what']);
          flagged.add(DocFlag(
            name: s(f['name']),
            value: s(f['value']),
            unit: s(f['unit']),
            flag: s(f['flag']),
            what: what.isEmpty ? null : what,
          ));
        }
      }
    }
    final trends = <DocTrend>[];
    final rawTrends = raw['trends'];
    if (rawTrends is List) {
      for (final t in rawTrends.take(8)) {
        if (t is Map && s(t['name']).isNotEmpty) {
          final d = s(t['direction']);
          trends.add(DocTrend(
            name: s(t['name']),
            prev: s(t['prev']),
            cur: s(t['cur']),
            unit: s(t['unit']),
            direction: (d == 'up' || d == 'down') ? d : 'same',
          ));
        }
      }
    }
    final notes = <String>[];
    final rawNotes = raw['notes'];
    if (rawNotes is List) {
      for (final n in rawNotes.take(4)) {
        if (s(n).trim().isNotEmpty) notes.add(s(n).trim());
      }
    }
    return DocumentAnalysis(
      head: s(raw['head']).trim(),
      flagged: flagged,
      trends: trends,
      notes: notes,
      modality: s(raw['modality']),
    );
  }
}
