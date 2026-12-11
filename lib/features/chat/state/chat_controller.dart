/// ============================================
/// ChatController - Display Layer Only
/// ============================================
///
/// RESPONSIBILITY:
/// - فقط نمایش پاسخ‌های backend
/// - ارسال پیام کاربر به backend
/// - هیچ تصمیم‌گیری یا logic ندارد
/// - همه متن‌ها از backend می‌آیند
/// ============================================

import '../../../core/locale/sedi_locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/user_profile_manager.dart';
import '../../../core/network/api_response.dart';
import '../../../data/dto/chat/chat_send_response.dart';
import '../../../data/dto/history_response.dart';
import '../../../data/dto/lifestyle_summary_response.dart';
import '../../../data/models/chat_link.dart';
import 'bubble_break.dart';
import '../../../data/models/chat_message.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/lifestyle_repository.dart';
import '../../../services/chat/chat_service.dart' as v1chat;
import '../../../services/chat/chat_stream_client.dart';
import 'package:flutter/foundation.dart';
import '../../../services/audio/audio_recorder_service.dart';
import '../../../core/voice/voice_player_controller.dart';
import '../../../core/voice/voice_reply_setting.dart';
import '../../../core/voice/voice_words.dart';
import 'a3_session_prefetch.dart';
import 'assistant_stream_pacer.dart';
import 'chat_return_policy.dart';
import 'natural_reveal.dart';

/// Current-day raw turns only. Backend [HistoryResponse.currentGroupKey] is day authority.
List<ChatMessage> currentDayMessagesFromHistory(HistoryResponse history) {
  final key = history.currentGroupKey;
  if (key == null || key.isEmpty) return const [];
  HistoryGroupItem? group;
  for (final item in history.items) {
    if (item.key == key) {
      group = item;
      break;
    }
  }
  if (group == null) return const [];

  final out = <ChatMessage>[];
  for (final turn in group.turns) {
    final created = DateTime.tryParse(turn.createdAt);
    if (turn.userMessage.trim().isNotEmpty) {
      out.add(
        ChatMessage(
          localId: 'history-${turn.id}-user',
          text: turn.userMessage,
          role: ChatRole.user,
          status: ChatMessageStatus.sent,
          createdAt: created,
          voiceAttachmentId: turn.voiceAttachmentId,
        ),
      );
    }
    final sedi = turn.sediResponse;
    if (sedi != null && sedi.trim().isNotEmpty) {
      final bubbles = BubbleBreak.parts(sedi); // R-166: the stored reply keeps its bubble breaks
      for (var n = 0; n < bubbles.length; n++) {
        out.add(
          ChatMessage(
            localId: n == 0 ? 'history-${turn.id}-sedi' : 'history-${turn.id}-sedi-$n',
            text: bubbles[n],
            role: ChatRole.assistant,
            status: ChatMessageStatus.sent,
            createdAt: created,
            turnId: n == bubbles.length - 1 ? turn.id : null, // R-184 am.3: the «listen» pill sits under the last bubble of a reply
          ),
        );
      }
    }
  }
  return out;
}

enum ConversationState {
  initializing, // در حال دریافت greeting از backend
  chatting, // مکالمه عادی
}

class ChatController extends ChangeNotifier {
  // ===============================
  // Animation States (for SediHeader)
  // ===============================

  bool isThinking = false;
  bool isSpeaking = false;

  /// R-073: the one-tap answers under Sedi's opener question (drawn inside her message box); cleared when the user speaks.
  List<String> quickReplies = const <String>[];
  bool isAlert = false;

  // ===============================
  // Language & Conversation State
  // ===============================

  String currentLanguage = 'en';
  ConversationState conversationState = ConversationState.initializing;

  // User Profile
  UserProfile _userProfile = UserProfile();

  // ===============================
  // Voice Recording
  // ===============================

  bool isRecording = false;
  int recordingDuration = 0;

  // ===============================
  // Messages
  // ===============================

  final List<ChatMessage> messages = [];

  /// [streamClient] is a test seam (R-166: the streamed path is covered by a fake stream); the app uses the real client.
  ChatController({ChatStreamClient? streamClient}) : _streamClient = streamClient ?? ChatStreamClient();

  final v1chat.ChatService _chatService = v1chat.ChatService();
  final ApiClient _api = ApiClient();
  final ChatStreamClient _streamClient;
  final LifestyleRepository _lifestyleRepo = LifestyleRepository();
  final AudioRecorderService _audioRecorder = AudioRecorderService();
  bool _initialized = false;

  /// P9: how many of [messages] are today's earlier chats restored from history, and whether the chat shows them
  /// collapsed behind a card because Sedi opened with a recap of them (the user can expand and keep going from there).
  int restoredTodayCount = 0;
  bool earlierTodayCollapsed = false;
  int? sourceNotificationId;
  int? activeHealthSubjectId;

  /// Stage 17.2: Cached lifestyle summary (in-memory, session only)
  LifestyleSummaryResponse? _cachedLifestyleSummary;
  bool _lifestyleSummaryLoading = false;
  String? _lifestyleSummaryError;

  LifestyleSummaryResponse? get cachedLifestyleSummary =>
      _cachedLifestyleSummary;
  bool get lifestyleSummaryLoading => _lifestyleSummaryLoading;
  String? get lifestyleSummaryError => _lifestyleSummaryError;

  /// Fetch lifestyle summary. Uses cache unless [forceRefresh] or no cache.
  Future<void> fetchLifestyleSummary({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedLifestyleSummary != null) {
      notifyListeners();
      return;
    }
    final userId = _userProfile.userId;
    if (userId == null) {
      _lifestyleSummaryError = 'Please sign in to see lifestyle summary';
      notifyListeners();
      return;
    }
    _lifestyleSummaryLoading = true;
    _lifestyleSummaryError = null;
    notifyListeners();
    try {
      final res = await _lifestyleRepo.fetchLifestyleSummary(
        userId: userId,
        lang: currentLanguage,
      );
      if (res.ok && res.data != null) {
        _cachedLifestyleSummary = res.data;
        _lifestyleSummaryError = null;
      } else {
        _lifestyleSummaryError = res.error?.message ?? 'Failed to load summary';
      }
    } catch (e) {
      _lifestyleSummaryError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _lifestyleSummaryLoading = false;
      notifyListeners();
    }
  }

  // ===============================
  // Initialization
  // ===============================

  Future<void> initialize({String? initialMessage, int? notificationId}) async {
    if (_initialized) {
      print('[ChatController] ⚠️ Already initialized, skipping');
      return;
    }
    _initialized = true;
    sourceNotificationId = notificationId;

    print('[ChatController] ========== INITIALIZE START ==========');

    currentLanguage = SediLocaleController.instance.languageCode;

    // A1->A3 speed: the opener request does not depend on the restored transcript, so it is already in
    // flight while history loads. Its text is still added AFTER the restored messages (order unchanged).
    // (A1 may already have started that very request while its logo moved: A3SessionPrefetch.)
    // It also does not depend on the stored profile, so it starts BEFORE that read (Javad 2026-10-31).
    _threadDay = ChatReturnPolicy.dayKey(DateTime.now());
    // A chat opened from a notification asks for ITS opener (source id): the plain prefetched one is dropped.
    if (sourceNotificationId != null) A3SessionPrefetch.take();
    final openFuture = initialMessage == null ? (A3SessionPrefetch.take() ?? _openSessionSoft()) : null;

    _userProfile = await UserProfileManager.loadProfile();

    conversationState = ConversationState.initializing;
    notifyListeners();

    await _restoreCurrentDayTranscript();

    if (initialMessage != null) {
      conversationState = ConversationState.chatting;
      notifyListeners();
      if (initialMessage.isNotEmpty) {
        _addSediMessage(initialMessage);
      }
      return;
    }

    try {
      final open = await openFuture!;
      if (open != null && open.ok && open.data != null) {
        final data = open.data!;
        if (data.language.isNotEmpty) {
          currentLanguage = data.language;
          await SediLocaleController.instance.reconcileFromBackendConfirmed(
            data.language,
          );
        }
        final text = data.message.trim().isNotEmpty
            ? data.message
            : (data.proactiveOpener ?? '').trim();
        if (text.isNotEmpty) {
          _addSediMessage(text, maxReveal: openerMaxReveal);
          quickReplies = List<String>.from(data.followupAskLabels);
          // The recap opener replaces the long transcript at the top of the window.
          earlierTodayCollapsed = restoredTodayCount > 0;
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ChatController] session/open failed: $e');
      }
    }

    conversationState = ConversationState.chatting;
    notifyListeners();
  }

  /// Opens the chat session; a failure is a null result (chat opens without an opener, as before).
  Future<ApiResponse<ChatSendResponse>?> _openSessionSoft() async {
    try {
      return await _chatService.openSession(
        language: currentLanguage,
        sourceNotificationId: sourceNotificationId,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ChatController] session/open failed: $e');
      }
      return null;
    }
  }

  /// Sedi's opener when the app opens or the user comes back is revealed in about three seconds at most.
  static const Duration openerMaxReveal = Duration(seconds: 3);

  /// The calendar day the thread on screen belongs to (device time).
  String? _threadDay;
  bool _returning = false;

  /// The user comes back after being away: a new day starts clean with one welcome; the same day collapses into the
  /// "earlier today" card with a one-sentence summary. Fail-open: any problem leaves the chat as it is.
  Future<void> handleReturn({required DateTime? pausedAt}) async {
    if (!_initialized || _returning) return;
    final now = DateTime.now();
    final action = ChatReturnPolicy.decide(
      now: now,
      pausedAt: pausedAt,
      threadDay: _threadDay,
      hasUserMessages: messages.any((m) => m.role == ChatRole.user),
      busy: conversationState == ConversationState.initializing || isThinking || isRecording,
    );
    if (action == ChatReturnAction.none) return;
    _returning = true;
    try {
      currentLanguage = SediLocaleController.instance.languageCode;
      final open = await _openSessionSoft();
      final text = open != null && open.ok && open.data != null
          ? (open.data!.message.trim().isNotEmpty ? open.data!.message : (open.data!.proactiveOpener ?? '').trim())
          : '';
      final asks = open != null && open.ok && open.data != null ? open.data!.followupAskLabels : const <String>[];
      if (action == ChatReturnAction.freshDay) {
        _finishRevealNow();
        messages.clear();
        restoredTodayCount = 0;
        earlierTodayCollapsed = false;
        _threadDay = ChatReturnPolicy.dayKey(now);
        quickReplies = const <String>[];
        if (text.isNotEmpty) {
          _addSediMessage(text, maxReveal: openerMaxReveal);
          quickReplies = List<String>.from(asks);
        }
        notifyListeners();
        return;
      }
      // Same day: only when Sedi has her summary; everything said so far goes behind the card.
      if (text.isEmpty) return;
      _finishRevealNow();
      restoredTodayCount = messages.length;
      _addSediMessage(text, maxReveal: openerMaxReveal);
      quickReplies = List<String>.from(asks);
      earlierTodayCollapsed = restoredTodayCount > 0;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) debugPrint('[ChatController] return handling failed: $e');
    } finally {
      _returning = false;
    }
  }

  Future<void> _restoreCurrentDayTranscript() async {
    try {
      final res = await _api.getRaw(
        '/memory/history',
        queryParams: {
          'group': 'daily',
          'limit': '40',
          'offset': '0',
        },
      );
      if (!res.ok || res.data == null) return;
      final hist = HistoryResponse.tryParse(res.data);
      if (hist == null) return;
      final restored = currentDayMessagesFromHistory(hist);
      if (restored.isEmpty) return;
      messages.addAll(restored);
      restoredTodayCount = restored.length;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ChatController] current-day history restore failed: $e');
      }
    }
  }

  // ===============================
  // User Text Message
  // ===============================

  /// Send user message to backend and display response
  /// NO frontend logic - backend decides everything
  Future<void> sendUserMessage(String text, {DateTime? createdAt, String? reuseLocalId, ChatMessage? carryVoice}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    quickReplies = const <String>[];
    _finishRevealNow();
    _pendingTurnId = null; // a reply still being spoken when the user writes again keeps no listen pill
    final localId = reuseLocalId ?? DateTime.now().microsecondsSinceEpoch.toString();
    // Do not mutate Account.preferred_language from typed language.
    currentLanguage = SediLocaleController.instance.languageCode;
    // R-184 am.6: Sedi answers with her voice when the speaker switch is on - her words are NOT typed live, they wait behind the voice bubble.
    final voiceMode = voiceReplyActive();

    final reuse = reuseLocalId == null ? -1 : messages.indexWhere((m) => m.localId == reuseLocalId);
    if (reuse >= 0) {
      messages[reuse] = messages[reuse].copyWith(text: trimmed, status: ChatMessageStatus.sending, voicePhase: ChatVoicePhase.none);
    } else {
      messages.add(
        ChatMessage.user(
          text: trimmed,
          localId: localId,
          status: ChatMessageStatus.sending,
          createdAt: createdAt,
          voiceAttachmentId: carryVoice?.voiceAttachmentId,
          voiceLocalPath: carryVoice?.voiceLocalPath,
          voiceLabel: carryVoice?.voiceLabel,
        ),
      );
    }
    isThinking = true;
    isSpeaking = false;
    notifyListeners();

    final streamLocalId = 'sedi-stream-$localId';
    var streamStarted = false;
    var streamBroken = false; // R-166: once the bubble separator has streamed in, the rest of the reply is NOT shown in this bubble
    final pacer = AssistantStreamPacer();

    try {
      final streamed = await _streamClient.sendStreaming(
        message: trimmed,
        language: currentLanguage,
        sourceNotificationId: sourceNotificationId,
        healthSubjectId: activeHealthSubjectId,
        onDelta: (delta) {
          if (voiceMode) return; // the words are shown (closed) in the voice bubble once the reply is complete
          void apply(String delta) {
            if (streamBroken) return;
            if (!streamStarted) {
              if (delta.contains(BubbleBreak.marker)) streamBroken = true;
              streamStarted = true;
              isThinking = false;
              isSpeaking = true;
              messages.add(
                ChatMessage.assistant(text: BubbleBreak.beforeBreak(delta), localId: streamLocalId),
              );
            } else {
              final idx =
                  messages.indexWhere((m) => m.localId == streamLocalId);
              if (idx >= 0) {
                final joined = messages[idx].text + delta;
                if (joined.contains(BubbleBreak.marker)) streamBroken = true;
                messages[idx] = ChatMessage.assistant(
                  text: BubbleBreak.beforeBreak(joined),
                  localId: streamLocalId,
                );
              }
            }
            notifyListeners();
          }

          final tokens = NaturalReveal.tokens(delta);
          for (final token in tokens) {
            pacer.enqueue(token, apply, gap: NaturalReveal.gapFor(token));
          }
        },
      );
      await pacer.whenIdle;

      if (streamed != null) {
        _setMessageStatus(localId, ChatMessageStatus.sent);
        _pendingTurnId = streamed.turnId;
        if (!streamStarted && streamed.message.trim().isNotEmpty) {
          await _appendAssistantResponse(streamed);
        } else if (streamStarted && streamed.message.trim().isNotEmpty) {
          final bubbles = BubbleBreak.parts(streamed.message); // R-166: the streamed reply keeps its bubble breaks (no break = the whole text, untouched)
          final idx = messages.indexWhere((m) => m.localId == streamLocalId);
          if (idx >= 0) {
            messages[idx] = ChatMessage.assistant(
              text: bubbles.first,
              localId: streamLocalId,
              links: bubbles.length == 1 ? streamed.links : const <ChatLink>[],
            );
          }
          if (bubbles.length > 1) {
            _followParts = bubbles.sublist(1);
            _followLinks = streamed.links;
          }
        }
        isThinking = false;
        isSpeaking = false;
        notifyListeners();
        _continueBubbles();
        return;
      }
    } catch (e) {
      pacer.cancel();
      isSpeaking = false;
      if (kDebugMode) {
        debugPrint('[ChatController] stream failed, JSON fallback: $e');
      }
    }
    isSpeaking = false;

    final response = await _chatService.sendMessage(
      message: trimmed,
      language: currentLanguage,
      sourceNotificationId: sourceNotificationId,
      healthSubjectId: activeHealthSubjectId,
    );

    if (!response.ok || response.data == null) {
      _setMessageStatus(localId, ChatMessageStatus.failed);
      isThinking = false;
      isSpeaking = false;
      notifyListeners();
      return;
    }

    _setMessageStatus(localId, ChatMessageStatus.sent);
    await _appendAssistantResponse(response.data!);
  }

  /// True while a request is in flight (editing is blocked meanwhile).
  bool get isBusy => isThinking || isSpeaking;

  /// Replace an earlier user message with edited text and ask again (D-093).
  ///
  /// The edited message takes the old one's place and timestamp; the replies
  /// (and any later turns) that belonged to the old wording are dropped from
  /// the on-screen transcript, then the edited text is sent. The backend has no
  /// edit endpoint, so it receives the edited text as the newest turn.
  Future<void> replaceUserMessage(String localId, String newText) async {
    final trimmed = newText.trim();
    if (trimmed.isEmpty || isBusy) return;
    final idx = messages.indexWhere((m) => m.localId == localId && m.isUser);
    if (idx < 0) {
      await sendUserMessage(trimmed);
      return;
    }
    final createdAt = messages[idx].createdAt;
    final old = messages[idx];
    messages.removeRange(idx, messages.length);
    notifyListeners();
    await sendUserMessage(trimmed, createdAt: createdAt, carryVoice: old); // a corrected voice message keeps its sound
  }

  Future<void> retryFailedMessage(String localId) async {
    final index = messages.indexWhere((m) => m.localId == localId);
    if (index < 0) return;
    final failed = messages[index];
    if (!failed.isUser || failed.status != ChatMessageStatus.failed) return;
    if (failed.voicePhase == ChatVoicePhase.failed) {
      await retryVoiceMessage(localId); // the words of a voice message were never read: read them again
      return;
    }

    _setMessageStatus(localId, ChatMessageStatus.sending);
    isThinking = true;
    isSpeaking = false;
    notifyListeners();

    final response = await _chatService.sendMessage(
      message: failed.text,
      language: currentLanguage,
      sourceNotificationId: sourceNotificationId,
      healthSubjectId: activeHealthSubjectId,
    );
    if (!response.ok || response.data == null) {
      _setMessageStatus(localId, ChatMessageStatus.failed);
      isThinking = false;
      isSpeaking = false;
      notifyListeners();
      return;
    }

    _setMessageStatus(localId, ChatMessageStatus.sent);
    await _appendAssistantResponse(response.data!);
  }

  Future<void> _appendAssistantResponse(ChatSendResponse data) async {
    isSpeaking = false;
    _pendingTurnId = data.turnId;
    if (data.userId != null && _userProfile.userId == null) {
      _userProfile = _userProfile.copyWith(userId: data.userId);
    }
    if (data.detectedName != null && data.detectedName!.trim().isNotEmpty) {
      _userProfile = _userProfile.copyWith(name: data.detectedName!.trim());
    }
    // Locale authority remains Account.preferred_language → SediLocaleController.
    // Do not mutate preferred_language from typed/chat response language alone.
    currentLanguage = SediLocaleController.instance.languageCode;
    _userProfile = _userProfile.copyWith(
      conversationCount: _userProfile.conversationCount + 1,
    );
    await UserProfileManager.saveProfile(_userProfile);

    if (data.message.trim().isNotEmpty) {
      final turn = data.turnId;
      if (turn != null && voiceReplyActive() && !data.links.any((l) => l.inBubble)) { // cards (doctors, search results) stay readable text
        _addVoiceBubble(data.message.trim(), turn, data.links); // R-184 am.6: the reply is a voice bubble, its words closed
      } else {
        _addSediMessage(data.message.trim(), links: data.links);
      }
    } else {
      isThinking = false;
      notifyListeners();
    }
  }

  void _setMessageStatus(String localId, ChatMessageStatus status) {
    final idx = messages.indexWhere((m) => m.localId == localId);
    if (idx < 0) return;
    messages[idx] = messages[idx].copyWith(status: status);
  }

  // ===============================
  // Sedi Message (Display Only)
  // ===============================

  void _addSediMessage(String text, {Duration? maxReveal, List<ChatLink> links = const <ChatLink>[], List<String> followParts = const <String>[], List<ChatLink> followLinks = const <ChatLink>[]}) {
    // R-166 (D-763 item 9): a reply with a bubble break is several bubbles - the first is spoken now, each next one follows when the one before is done.
    final bubbles = BubbleBreak.parts(text);
    if (bubbles.length > 1) {
      _addSediMessage(bubbles.first, maxReveal: maxReveal, followParts: bubbles.sublist(1), followLinks: links);
      return;
    }
    text = bubbles.first;
    // A new Sedi message supersedes older one-tap answers; the opener sets its own right AFTER this call (R-073).
    quickReplies = const <String>[];
    isThinking = false;
    _finishRevealNow();
    _followParts = followParts;
    _followLinks = followLinks;
    // R-120 am.4 (Javad 2026-11-28): a doctor introduction is revealed in its OWN bubbles from the first moment - the opening line word by
    // word, then each doctor's card whole (his «•» line is one chunk and his link arrives with it), then the closing text in its bubble.
    final doctors = links.where((l) => l.inBubble && !l.isArticle).toList(); // R-157: search-result cards appear once the text is spoken
    bool startsDoctor(String line) => doctors.any((d) => d.startsDoctorLine(line));
    final tokens = doctors.isEmpty ? NaturalReveal.tokens(text) : NaturalReveal.tokensKeepingItems(text, startsDoctor);
    if (tokens.length <= 1) {
      isSpeaking = false;
      messages.add(ChatMessage(text: text, role: ChatRole.assistant, links: links));
      notifyListeners();
      _continueBubbles();
      return;
    }

    // Javad 2026-10-29: Sedi's text is always "streamed" - word by word, slowly and naturally - also when the
    // answer (or the opener) arrives in one piece. The speaking state lasts until the last word.
    final id = 'sedi-reveal-${DateTime.now().microsecondsSinceEpoch}';
    final pacer = AssistantStreamPacer();
    _revealPacer = pacer;
    _revealId = id;
    _revealFull = text;
    _revealLinks = links;
    isSpeaking = true;
    var shown = false;
    final gaps = NaturalReveal.gapsFor(tokens, maxTotal: maxReveal);
    // R-120 am.4 (Javad 2026-11-28, second phone test): a doctor's card is TYPED like Sedi's text - his «•» line opens his bubble with the
    // first word of his title, then the rest of the title, his place, his phone, the note and finally his link, piece by piece. The next
    // doctor starts after a short pause once this card is complete.
    final steps = <_RevealStep>[];
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final matching = doctors.where((d) => d.startsDoctorLine(token));
      if (matching.isEmpty) {
        steps.add(_RevealStep(token, null, 0, gaps[i]));
        continue;
      }
      final doctor = matching.first;
      final pieces = doctor.revealPieces;
      for (var u = 1; u <= pieces.length; u++) {
        final piece = pieces[u - 1];
        final gap = u == pieces.length
            ? NaturalReveal.itemPause
            : piece == doctor.phone
                ? const Duration(milliseconds: 300)
                : NaturalReveal.gapFor(piece, total: tokens.length);
        steps.add(_RevealStep(u == 1 ? token : '', doctor, u, gap));
      }
    }
    final typed = <ChatLink, int>{};
    for (final step in steps) {
      pacer.enqueue(
        step.text.isEmpty ? '​' : step.text, // the pacer skips empty chunks; a card-only step appends nothing
        (_) {
          final doctor = step.doctor;
          if (doctor != null) typed[doctor] = step.units;
          final cards = doctors.isEmpty
              ? const <ChatLink>[]
              : [
                  for (final d in doctors)
                    if (typed.containsKey(d)) typed[d]! >= d.revealPieces.length ? d : d.revealedTo(typed[d]!),
                ];
          if (!shown) {
            shown = true;
            messages.add(ChatMessage.assistant(text: step.text, localId: id, links: cards));
          } else {
            final idx = messages.indexWhere((m) => m.localId == id);
            if (idx >= 0) {
              messages[idx] = ChatMessage.assistant(text: messages[idx].text + step.text, localId: id, links: cards);
            }
          }
          notifyListeners();
        },
        gap: step.gap,
      );
    }
    pacer.whenIdle.then((_) {
      if (_revealId == id) {
        _attachLinks(id, links); // the links appear once the text is fully spoken
        _revealId = null;
        _revealPacer = null;
        isSpeaking = false;
        notifyListeners();
        _continueBubbles();
      }
    });
  }

  // R-184 am.3: the stored turn of the reply being shown; it is put on the LAST bubble once the whole reply is spoken (the «listen» pill),
  // and, when the «Sedi replies with voice» switch is on, the reply is read aloud.
  int? _pendingTurnId;

  /// R-184 am.6: true while Sedi answers with her voice (the speaker switch is on and the reader is available). Replaceable in tests.
  @visibleForTesting
  bool Function() voiceReplyActive = () {
    final setting = VoiceReplySetting.instance;
    return setting.enabled && setting.speakAvailable;
  };

  /// R-184 am.6: links the sent chat turn to the voice message it came from (the app sets it; the server keeps the sound while retention is on).
  Future<void> Function(int attachmentId, String text)? voiceLinkHook;

  /// R-184 am.6: Sedi's reply as ONE voice bubble (all its bubbles' words together, closed); her voice starts at once.
  void _addVoiceBubble(String text, int turnId, List<ChatLink> links) {
    quickReplies = const <String>[];
    isThinking = false;
    isSpeaking = false;
    _finishRevealNow();
    _followParts = const <String>[];
    _followLinks = const <ChatLink>[];
    _pendingTurnId = null; // the voice bubble IS the player: no «listen» pill and no second auto-play
    final whole = BubbleBreak.parts(text).join('\n\n');
    messages.add(ChatMessage.assistant(text: whole, links: links, voiceTurnId: turnId));
    notifyListeners();
    try {
      replyReadyHook(turnId);
    } catch (_) {}
  }

  @visibleForTesting
  void showVoiceBubbleForTest(String text, int turnId) => _addVoiceBubble(text, turnId, const <ChatLink>[]);

  /// R-184 am.6: the user's voice message goes to the chat at once; its words are read ([transcribe]) and then sent to Sedi on their own.
  Future<void> sendVoiceMessage({required String path, required String label, required Future<VoiceWords?> Function() transcribe}) async {
    final localId = DateTime.now().microsecondsSinceEpoch.toString();
    messages.add(ChatMessage.userVoice(localId: localId, path: path, label: label));
    _voiceRetry[localId] = transcribe;
    notifyListeners();
    await _readWordsAndSend(localId, transcribe);
  }

  /// The words of a voice message could not be read: try again.
  Future<void> retryVoiceMessage(String localId) async {
    final again = _voiceRetry[localId];
    final idx = messages.indexWhere((m) => m.localId == localId);
    if (again == null || idx < 0) return;
    messages[idx] = messages[idx].copyWith(status: ChatMessageStatus.sending, voicePhase: ChatVoicePhase.transcribing);
    notifyListeners();
    await _readWordsAndSend(localId, again);
  }

  final Map<String, Future<VoiceWords?> Function()> _voiceRetry = <String, Future<VoiceWords?> Function()>{};

  Future<void> _readWordsAndSend(String localId, Future<VoiceWords?> Function() transcribe) async {
    VoiceWords? words;
    try {
      words = await transcribe();
    } catch (_) {
      words = null;
    }
    if (_disposed) return; // the chat was left (or the account logged out) while the words were being read: nothing is sent, nothing notified
    final idx = messages.indexWhere((m) => m.localId == localId);
    if (idx < 0) return;
    if (words == null || words.text.trim().isEmpty) {
      messages[idx] = messages[idx].copyWith(status: ChatMessageStatus.failed, voicePhase: ChatVoicePhase.failed);
      notifyListeners();
      return;
    }
    messages[idx] = messages[idx].copyWith(voiceAttachmentId: words.attachmentId);
    _voiceRetry.remove(localId);
    await sendUserMessage(words.text, reuseLocalId: localId);
    if (_disposed) return;
    final link = voiceLinkHook;
    if (link != null) {
      try {
        await link(words.attachmentId, words.text.trim());
      } catch (_) {} // fail-open: the chat never depends on the link
    }
  }

  /// What happens when a reply is complete and has its turn id. Replaceable in tests.
  @visibleForTesting
  void Function(int turnId) replyReadyHook = (turnId) {
    final setting = VoiceReplySetting.instance;
    if (setting.enabled && setting.speakAvailable) VoicePlayerController.instance.autoPlayTurn(turnId);
  };

  /// R-185 V1d: the user's message [text] was sent from a voice message - its player shows on that bubble.
  void attachVoiceToUserMessage(String text, int attachmentId) {
    final wanted = text.trim();
    final idx = messages.lastIndexWhere((m) => m.role == ChatRole.user && m.text.trim() == wanted);
    if (idx < 0) return;
    messages[idx] = messages[idx].copyWith(voiceAttachmentId: attachmentId);
    notifyListeners();
  }

  void _attachPendingTurn() {
    final id = _pendingTurnId;
    if (id == null) return;
    _pendingTurnId = null;
    final idx = messages.lastIndexWhere((m) => m.role == ChatRole.assistant);
    if (idx < 0) return;
    messages[idx] = messages[idx].copyWith(turnId: id);
    notifyListeners();
    try {
      replyReadyHook(id);
    } catch (_) {}
  }

  List<String> _followParts = const <String>[];
  List<ChatLink> _followLinks = const <ChatLink>[];
  int _bubbleEpoch = 0;

  /// R-166: after a bubble is spoken, the next bubble of the same reply follows (a short pause; the user typing something new cancels the rest).
  void _continueBubbles() {
    if (_followParts.isEmpty) {
      if (_revealId == null) _attachPendingTurn(); // a reply still being revealed attaches when its reveal ends (Codex P2)
      return;
    }
    final next = _followParts.first;
    final rest = _followParts.sublist(1);
    final carried = _followLinks;
    final epoch = _bubbleEpoch;
    _followParts = const <String>[];
    _followLinks = const <ChatLink>[];
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (epoch != _bubbleEpoch) return;
      _addSediMessage(next, links: rest.isEmpty ? carried : const <ChatLink>[], followParts: rest, followLinks: carried);
    });
  }

  /// Test seam for the reveal of one Sedi reply (R-120 am.4).
  @visibleForTesting
  void revealSediMessageForTest(String text, {List<ChatLink> links = const <ChatLink>[], int? turnId}) {
    _pendingTurnId = turnId;
    _addSediMessage(text, links: links);
  }

  AssistantStreamPacer? _revealPacer;
  String? _revealId;
  String _revealFull = '';
  List<ChatLink> _revealLinks = const <ChatLink>[];

  void _attachLinks(String id, List<ChatLink> links) {
    if (links.isEmpty) return;
    final idx = messages.indexWhere((m) => m.localId == id);
    if (idx >= 0) messages[idx] = messages[idx].copyWith(links: links);
  }

  /// A reveal in progress shows its whole text at once (the user sent something new, or the screen closes).
  void _finishRevealNow() {
    _bubbleEpoch++;
    final id = _revealId;
    if (id == null) return;
    _revealPacer?.cancel();
    final idx = messages.indexWhere((m) => m.localId == id);
    if (idx >= 0) {
      messages[idx] = ChatMessage.assistant(text: _revealFull, localId: id, links: _revealLinks);
    }
    _revealId = null;
    _revealPacer = null;
    isSpeaking = false;
  }

  /// Presentation-only Lifestyle/context starter. Never SPEAKING; never auto-send.
  void insertPresentationAssistantMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    // A presentation-only message (e.g. a Lifestyle starter) must never inherit the opener's answers (Codex P2 on PR #19).
    quickReplies = const <String>[];
    isThinking = false;
    isSpeaking = false;
    messages.add(ChatMessage.assistant(text: trimmed));
    notifyListeners();
  }

  // ===============================
  // Voice Recording (Stage 24: MVP local file; no voice-to-text yet)
  // ===============================

  /// Returns true if recording started, false if permission denied or error.
  Future<bool> startVoiceRecording() async {
    try {
      final granted = await _audioRecorder.ensurePermission();
      if (!granted) return false;
      await _audioRecorder.start();
      isRecording = true;
      recordingDuration = 0;
      notifyListeners();
      _tickRecordingTimer();
      return true;
    } catch (e) {
      if (kDebugMode)
        debugPrint('[ChatController] startVoiceRecording error: $e');
      return false;
    }
  }

  /// Stops recording and returns the local file path, or null on error.
  Future<String?> stopVoiceRecording() async {
    try {
      final path = await _audioRecorder.stop();
      isRecording = false;
      notifyListeners();
      return path;
    } catch (e) {
      if (kDebugMode)
        debugPrint('[ChatController] stopVoiceRecording error: $e');
      isRecording = false;
      notifyListeners();
      return null;
    }
  }

  void _tickRecordingTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!isRecording) return;
      recordingDuration++;
      notifyListeners();
      _tickRecordingTimer();
    });
  }

  String get recordingTimeFormatted {
    final m = recordingDuration ~/ 60;
    final s = recordingDuration % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  // ===============================
  // Last message (UI helper)
  // ===============================

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  bool _disposed = false; // R-184 am.6 (Codex P2): a voice message still being read must not send anything after the page is gone

  @override
  void dispose() {
    _disposed = true;
    _voiceRetry.clear();
    _bubbleEpoch++; // R-166 (Codex P2): a pending next bubble must not run on a disposed controller
    _followParts = const <String>[];
    _revealPacer?.cancel();
    _streamClient.dispose();
    super.dispose();
  }
}

/// R-120 am.4: one step of a reveal - text to append (may be empty) and/or how far one doctor's card is typed.
class _RevealStep {
  final String text;
  final ChatLink? doctor;
  final int units;
  final Duration gap;

  const _RevealStep(this.text, this.doctor, this.units, this.gap);
}
