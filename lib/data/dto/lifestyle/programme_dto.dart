/// R-149 / R-145..R-148: the app's read models of the programmes Sedi prepares with the user (nutrition or exercise).
/// Parsing is tolerant: a missing or odd field never throws.

int? _int(Object? v) =>
    v is num ? v.round() : (v is String ? int.tryParse(v) : null);

String _str(Object? v) => v is String ? v : '';

Map<String, dynamic> _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _list(Object? v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

/// Planned vs done sessions of a week or a month, with the percent (null while nothing was planned).
class ProgrammeAdherence {
  final int planned;
  final int done;
  final int? percent;

  const ProgrammeAdherence({this.planned = 0, this.done = 0, this.percent});

  factory ProgrammeAdherence.fromJson(Object? json) {
    final j = _map(json);
    return ProgrammeAdherence(
        planned: _int(j['planned']) ?? 0,
        done: _int(j['done']) ?? 0,
        percent: _int(j['percent']));
  }
}

/// One step of a programme: an exercise (name, minutes, kcal) or a meal (foods, kcal), with its time of day when set.
class ProgrammeItem {
  final String key;
  final String name;
  final String time;
  final int minutes;
  final int kcal;
  final String slot;

  const ProgrammeItem(
      {required this.key,
      this.name = '',
      this.time = '',
      this.minutes = 0,
      this.kcal = 0,
      this.slot = ''});

  factory ProgrammeItem.fromJson(Map<String, dynamic> j) => ProgrammeItem(
        key: _str(j['key']),
        name: _str(j['name']),
        time: _str(j['time']),
        minutes: _int(j['minutes']) ?? 0,
        kcal: _int(j['kcal']) ?? 0,
        slot: _str(j['slot']),
      );
}

/// One programme card: the name the user (or Sedi) gave it, how to run it (items) and its weekly / monthly progress.
class ProgrammeCard {
  final String id;
  final String domain;
  final String title;
  final String status;
  final String note;
  final List<ProgrammeItem> items;
  final ProgrammeAdherence week;
  final ProgrammeAdherence month;
  final String lastRating;

  const ProgrammeCard({
    required this.id,
    required this.domain,
    required this.title,
    this.status = 'active',
    this.note = '',
    this.items = const [],
    this.week = const ProgrammeAdherence(),
    this.month = const ProgrammeAdherence(),
    this.lastRating = '',
  });

  bool get active => status == 'active';

  factory ProgrammeCard.fromJson(Map<String, dynamic> j) => ProgrammeCard(
        id: _str(j['id']),
        domain: _str(j['domain']),
        title: _str(j['title']),
        status: _str(j['status']).isEmpty ? 'active' : _str(j['status']),
        note: _str(j['note']),
        items: _list(j['items'])
            .map(ProgrammeItem.fromJson)
            .where((i) => i.key.isNotEmpty)
            .toList(),
        week: ProgrammeAdherence.fromJson(j['week']),
        month: ProgrammeAdherence.fromJson(j['month']),
        lastRating: _str(_map(j['last_feedback'])['rating']),
      );
}

/// `GET /lifestyle/programmes`
class ProgrammeList {
  final List<ProgrammeCard> programmes;

  const ProgrammeList({this.programmes = const []});

  factory ProgrammeList.fromJson(Object? json) => ProgrammeList(
      programmes: _list(_map(json)['programmes'])
          .map(ProgrammeCard.fromJson)
          .where((p) => p.id.isNotEmpty)
          .toList());
}

/// One bucket of the chart of ONE programme (done sessions against the planned ones).
class ProgrammePoint {
  final String day;
  final int sessions;
  final int planned;

  const ProgrammePoint(
      {required this.day, this.sessions = 0, this.planned = 0});
}

/// `GET /lifestyle/programmes/{id}/progress`
class ProgrammeProgress {
  final String title;
  final int days;
  final int step;
  final List<ProgrammePoint> points;
  final int sessionsDone;
  final int sessionsPlanned;
  final int? percent;
  final ProgrammeAdherence week;
  final ProgrammeAdherence month;

  const ProgrammeProgress({
    this.title = '',
    this.days = 30,
    this.step = 1,
    this.points = const [],
    this.sessionsDone = 0,
    this.sessionsPlanned = 0,
    this.percent,
    this.week = const ProgrammeAdherence(),
    this.month = const ProgrammeAdherence(),
  });

  bool get hasData => points.any((p) => p.sessions > 0 || p.planned > 0);

  factory ProgrammeProgress.fromJson(Object? json) {
    final j = _map(json);
    final summary = _map(j['summary']);
    return ProgrammeProgress(
      title: _str(_map(j['programme'])['title']),
      days: _int(j['days']) ?? 30,
      step: _int(j['step']) ?? 1,
      points: _list(j['points'])
          .map((p) => ProgrammePoint(
              day: _str(p['day']),
              sessions: _int(p['sessions']) ?? 0,
              planned: _int(p['planned']) ?? 0))
          .toList(),
      sessionsDone: _int(summary['sessions_done']) ?? 0,
      sessionsPlanned: _int(summary['sessions_planned']) ?? 0,
      percent: _int(summary['percent']),
      week: ProgrammeAdherence.fromJson(summary['week']),
      month: ProgrammeAdherence.fromJson(summary['month']),
    );
  }
}
