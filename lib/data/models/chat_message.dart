/// ============================================
/// ChatMessage - Model
/// ============================================
///
/// RESPONSIBILITY:
/// - فقط data model
/// - بدون UI
/// - بدون logic
/// ============================================

import 'chat_link.dart';

enum ChatRole { user, assistant, system }

enum ChatMessageStatus { sending, sent, failed }

/// R-184 am.6: a user voice message while its words are being read / when reading them failed.
enum ChatVoicePhase { none, transcribing, failed }

class ChatMessage {
  final String localId;
  final String? id;
  final String text;
  final ChatRole role;
  final DateTime createdAt;
  final ChatMessageStatus status;
  final String? type; // نوع پیام: "normal", "notification"
  final String? title; // عنوان (برای notification)
  final List<String>? quickReplies; // پاسخ‌های سریع (برای notification)

  /// R-107 am.3: doctor-introduction links, shown as blue lines OUTSIDE the bubble.
  final List<ChatLink> links;

  /// R-184 am.3: the stored chat turn this Sedi bubble belongs to (set on the LAST bubble of a reply) - the «listen» pill reads it aloud.
  final int? turnId;

  /// R-185 V1d: the voice message this USER message came from (its player shows while the audio is kept).
  final int? voiceAttachmentId;

  /// R-184 am.6: Sedi's reply shown as a VOICE bubble (words closed until the user opens them): the stored turn that is spoken.
  final int? voiceTurnId;

  /// R-184 am.6: the user's own recording that is still on the phone, its length text («0:07») and the state of its words.
  final String? voiceLocalPath;
  final String? voiceLabel;
  final ChatVoicePhase voicePhase;

  ChatMessage({
    String? localId,
    this.id,
    required this.text,
    required this.role,
    DateTime? createdAt,
    this.status = ChatMessageStatus.sent,
    this.type,
    this.title,
    this.quickReplies,
    this.links = const <ChatLink>[],
    this.turnId,
    this.voiceAttachmentId,
    this.voiceTurnId,
    this.voiceLocalPath,
    this.voiceLabel,
    this.voicePhase = ChatVoicePhase.none,
  })  : localId = localId ?? DateTime.now().microsecondsSinceEpoch.toString(),
        createdAt = createdAt ?? DateTime.now();

  factory ChatMessage.user({
    required String text,
    String? localId,
    ChatMessageStatus status = ChatMessageStatus.sending,
    DateTime? createdAt,
    int? voiceAttachmentId,
    String? voiceLocalPath,
    String? voiceLabel,
  }) {
    return ChatMessage(
      localId: localId,
      text: text,
      role: ChatRole.user,
      status: status,
      createdAt: createdAt,
      voiceAttachmentId: voiceAttachmentId,
      voiceLocalPath: voiceLocalPath,
      voiceLabel: voiceLabel,
    );
  }

  factory ChatMessage.assistant({
    required String text,
    String? localId,
    List<ChatLink> links = const <ChatLink>[],
    int? turnId,
    int? voiceTurnId,
  }) {
    return ChatMessage(
      localId: localId,
      text: text,
      role: ChatRole.assistant,
      status: ChatMessageStatus.sent,
      links: links,
      turnId: turnId,
      voiceTurnId: voiceTurnId,
    );
  }

  /// R-184 am.6: the user's voice message, sent to the chat at once; its words fill in when they are read.
  factory ChatMessage.userVoice({
    required String localId,
    required String path,
    required String label,
  }) {
    return ChatMessage(
      localId: localId,
      text: '',
      role: ChatRole.user,
      status: ChatMessageStatus.sending,
      voiceLocalPath: path,
      voiceLabel: label,
      voicePhase: ChatVoicePhase.transcribing,
    );
  }

  ChatMessage copyWith({
    String? text,
    ChatMessageStatus? status,
    List<ChatLink>? links,
    int? turnId,
    int? voiceAttachmentId,
    ChatVoicePhase? voicePhase,
  }) {
    return ChatMessage(
      localId: localId,
      id: id,
      text: text ?? this.text,
      role: role,
      createdAt: createdAt,
      status: status ?? this.status,
      type: type,
      title: title,
      quickReplies: quickReplies,
      links: links ?? this.links,
      turnId: turnId ?? this.turnId,
      voiceAttachmentId: voiceAttachmentId ?? this.voiceAttachmentId,
      voiceTurnId: voiceTurnId,
      voiceLocalPath: voiceLocalPath,
      voiceLabel: voiceLabel,
      voicePhase: voicePhase ?? this.voicePhase,
    );
  }

  // Legacy compatibility
  bool get isSedi => role == ChatRole.assistant || role == ChatRole.system;
  bool get isUser => role == ChatRole.user;
}
