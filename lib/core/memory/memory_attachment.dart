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
    this.audioAvailable,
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

  /// R-185 V1a: a voice message's SOUND is still kept (the words always are); null for anything that is not a voice message.
  final bool? audioAvailable;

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
      audioAvailable: m['audio_available'] is bool ? m['audio_available'] as bool : null,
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
    this.meds = const [],
    this.alerts = const [],
    this.pack,
  });
  final String head;
  final List<DocFlag> flagged;
  final List<DocTrend> trends;
  final List<String> notes;
  final String modality;

  /// R-171 D1b: the medicines of a read prescription (as printed) and the plain warnings about them.
  final List<DocMed> meds;
  final List<DocAlert> alerts;

  /// R-172: a photographed medicine pack (ONE medicine, a short introduction and the question about the user's purpose).
  final DocPack? pack;

  /// true when the medicine-pack card can be drawn.
  bool get isPackCard => pack != null && pack!.name.isNotEmpty;

  /// true when the prescription card can be drawn (some printed detail, a warning, or an already-tracked medicine).
  bool get isRxCard => !isPackCard && meds.isNotEmpty && (alerts.isNotEmpty || meds.any((m) => m.detail.isNotEmpty || m.tracked));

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
    final meds = <DocMed>[];
    final rawMeds = raw['medications'];
    if (rawMeds is List) {
      for (final d in rawMeds.take(15)) {
        if (d is Map && s(d['name']).isNotEmpty) {
          meds.add(DocMed(
            name: s(d['name']),
            strength: s(d['strength']),
            form: s(d['form']),
            frequency: s(d['frequency']),
            duration: s(d['duration']),
            state: s(d['state']),
          ));
        }
      }
    }
    final alerts = <DocAlert>[];
    final rawAlerts = raw['alerts'];
    if (rawAlerts is List) {
      for (final a in rawAlerts.take(10)) {
        if (a is Map && s(a['text']).trim().isNotEmpty) {
          alerts.add(DocAlert(kind: s(a['kind']), name: s(a['name']), text: s(a['text']).trim()));
        }
      }
    }
    DocPack? pack;
    final rawPack = raw['pack'];
    if (rawPack is Map && s(rawPack['name']).trim().isNotEmpty) {
      pack = DocPack(
        name: s(rawPack['name']).trim(),
        facts: s(rawPack['facts']).trim(),
        intro: s(rawPack['intro']).trim(),
        question: s(rawPack['question']).trim(),
      );
    }
    return DocumentAnalysis(
      pack: pack,
      meds: meds,
      alerts: alerts,
      head: s(raw['head']).trim(),
      flagged: flagged,
      trends: trends,
      notes: notes,
      modality: s(raw['modality']),
    );
  }
}

/// R-172: what the app shows for a photographed medicine pack.
class DocPack {
  const DocPack({required this.name, this.facts = '', this.intro = '', this.question = ''});
  final String name;
  final String facts;
  final String intro;
  final String question;
}

/// One medicine of a read prescription: exactly what the document printed + whether it is already among the user's reminders.
class DocMed {
  const DocMed({required this.name, this.strength = '', this.form = '', this.frequency = '', this.duration = '', this.state = ''});
  final String name;
  final String strength;
  final String form;
  final String frequency;
  final String duration;

  /// new | tracked | '' (unknown)
  final String state;
  bool get tracked => state == 'tracked';

  /// «500 mg • tablet • twice a day • 30 days» (only what was printed)
  String get detail => [strength, form, frequency, duration].where((x) => x.isNotEmpty).join(' \u2022 ');
}

/// A plain warning about the prescription (a medicine listed twice, or a name equal to a stated allergy).
class DocAlert {
  const DocAlert({required this.kind, required this.name, required this.text});
  final String kind;
  final String name;
  final String text;
}
