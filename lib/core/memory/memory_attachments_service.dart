import '../network/api_client.dart';
import '../network/api_response.dart';
import 'memory_attachment.dart';

/// Client of the I7 attachment endpoints (R-021 / M4). The backend answers 404 FEATURE_DISABLED until its flag is on.
///
/// POST   /memory/attachments                 (multipart, field "file")
/// POST   /memory/attachments/{id}/process    (document: read; voice: transcribe)
/// POST   /memory/attachments/{id}/confirm    (the user says "remember this")
/// DELETE /memory/attachments/{id}
class MemoryAttachmentsService {
  MemoryAttachmentsService({ApiClient? apiClient})
      : _api = apiClient ?? ApiClient();

  final ApiClient _api;

  Future<ApiResponse<MemoryAttachment>> upload({
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) {
    return _api.postMultipart<MemoryAttachment>(
      '/memory/attachments',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
      contentType: mimeType,
      parser: MemoryAttachment.tryParse,
    );
  }

  Future<ApiResponse<MemoryAttachment>> get(int id) {
    return _api.get<MemoryAttachment>('/memory/attachments/$id', parser: MemoryAttachment.tryParse);
  }

  /// R-185 V1a: after the voice message was sent as a chat message, the stored turn keeps a pointer to it (history can then show the player).
  Future<ApiResponse<bool>> linkTurn(int id, {String? message}) {
    return _api.post<bool>(
      '/memory/attachments/$id/link-turn',
      body: (message == null || message.trim().isEmpty) ? null : {'message': message},
      parser: (d) => d is Map && d['linked'] == true,
    );
  }

  Future<ApiResponse<MemoryAttachment>> process(int id) {
    return _api.postLongRunning<MemoryAttachment>(
      '/memory/attachments/$id/process',
      parser: MemoryAttachment.tryParse,
    );
  }

  Future<ApiResponse<MemoryAttachment>> confirm(int id) {
    return _api.post<MemoryAttachment>(
      '/memory/attachments/$id/confirm',
      parser: MemoryAttachment.tryParse,
    );
  }

  /// «Yes, put the next visit printed on this document in my plan» (confirmed documents only).
  Future<ApiResponse<bool>> acceptNextVisit(int id, {String? time}) {
    return _api.post<bool>(
      '/memory/attachments/$id/accept-next-visit',
      queryParams: (time == null || time.isEmpty) ? null : {'time': time},
      parser: (d) => d is Map && (d['created'] == true || d['duplicate'] == true),
    );
  }

  /// What to bring and say at a doctor visit, built from the user's own recorded picture.
  Future<ApiResponse<String>> previsitChecklist() {
    return _api.get<String>(
      '/memory/previsit-checklist',
      parser: (d) => d is Map ? (d['text'] ?? '').toString() : null,
    );
  }

  Future<ApiResponse<bool>> delete(int id) {
    return _api.delete<bool>(
      '/memory/attachments/$id',
      parser: (d) => d is Map && d['deleted'] == true,
    );
  }
}
