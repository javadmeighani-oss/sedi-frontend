/// DTO for GET /memory/history response.
/// Backend: { "group": "...", "items": [ { "key": "...", "turns": [ ... ] } ] }

class HistoryTurnItem {
  final int id;
  final String createdAt;
  final String userMessage;
  final String? sediResponse;
  final String? language;

  /// R-185 V1d: the voice message this turn came from (the app shows its player while the audio is kept).
  final int? voiceAttachmentId;

  const HistoryTurnItem({
    required this.id,
    required this.createdAt,
    required this.userMessage,
    this.sediResponse,
    this.language,
    this.voiceAttachmentId,
  });

  factory HistoryTurnItem.fromJson(Map<String, dynamic> json) {
    return HistoryTurnItem(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      createdAt: json['created_at']?.toString() ?? '',
      userMessage: json['user_message']?.toString() ?? '',
      sediResponse: json['sedi_response']?.toString(),
      language: json['language']?.toString(),
      voiceAttachmentId: json['voice'] is Map && (json['voice'] as Map)['attachment_id'] is int ? (json['voice'] as Map)['attachment_id'] as int : null,
    );
  }
}

class HistoryGroupItem {
  final String key;
  final List<HistoryTurnItem> turns;

  const HistoryGroupItem({
    required this.key,
    required this.turns,
  });

  factory HistoryGroupItem.fromJson(Map<String, dynamic> json) {
    final turnsList = json['turns'];
    final list = turnsList is List
        ? (turnsList)
            .map((e) => HistoryTurnItem.fromJson(e is Map<String, dynamic> ? e : <String, dynamic>{}))
            .toList()
        : <HistoryTurnItem>[];
    return HistoryGroupItem(
      key: json['key']?.toString() ?? '',
      turns: list,
    );
  }
}

class HistoryResponse {
  final String group;
  final String? timezone;
  final String? currentGroupKey;
  final List<HistoryGroupItem> items;

  const HistoryResponse({
    required this.group,
    required this.items,
    this.timezone,
    this.currentGroupKey,
  });

  static HistoryResponse? tryParse(Object? data) {
    if (data is! Map) return null;
    final map = Map<String, dynamic>.from(data);
    if (map.containsKey('items')) {
      return HistoryResponse.fromJson(map);
    }
    final inner = map['data'];
    if (inner is Map) {
      return HistoryResponse.fromJson(Map<String, dynamic>.from(inner));
    }
    return null;
  }

  factory HistoryResponse.fromJson(Map<String, dynamic> json) {
    final itemsList = json['items'];
    final list = itemsList is List
        ? (itemsList)
            .map((e) => HistoryGroupItem.fromJson(e is Map<String, dynamic> ? e : <String, dynamic>{}))
            .toList()
        : <HistoryGroupItem>[];
    final current = json['current_group_key']?.toString().trim();
    final tz = json['timezone']?.toString().trim();
    return HistoryResponse(
      group: json['group']?.toString() ?? 'daily',
      timezone: (tz == null || tz.isEmpty) ? null : tz,
      currentGroupKey: (current == null || current.isEmpty) ? null : current,
      items: list,
    );
  }
}
