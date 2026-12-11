import 'dart:io';

import '../../../../core/voice/voice_local_recordings.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/memory/memory_attachment.dart';
import '../../../../core/memory/memory_attachments_service.dart';
import '../../../../core/network/api_response.dart';
import '../../../../core/theme/app_theme.dart';
import '../gate3_localization.dart';
import '../gate3_memory_l10n.dart';
import 'gate3_document_card.dart';
import 'gate3_wait_ring.dart';

enum Gate3AttachmentSource { camera, gallery, file }

class _Picked {
  const _Picked(this.bytes, this.name, this.mime);
  final List<int> bytes;
  final String name;
  final String mime;
}

/// A recorded voice message after transcription: its words (put in the composer, never auto-sent) and its id (R-185 V1d).
class VoiceDraft {
  const VoiceDraft({required this.text, required this.attachmentId});
  final String text;
  final int attachmentId;

  /// The user may correct the words before sending; it is still this voice message while at least half of the shorter text's words are shared.
  static bool sameWords(String a, String b) {
    Set<String> words(String t) => t.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();
    final x = words(a);
    final y = words(b);
    if (x.isEmpty || y.isEmpty) return false;
    final shared = x.intersection(y).length;
    final shorter = x.length < y.length ? x.length : y.length;
    return shared * 2 >= shorter;
  }
}

/// R-021 / M4: documents, images and voice from the chat box.
///
/// Documents/images: pick -> upload -> Sedi reads it -> a result sheet where the USER decides to keep it in memory,
/// talk about it, or delete it. Voice: record -> transcribe -> the transcript is put in the composer (never auto-sent).
class Gate3AttachmentFlow {
  Gate3AttachmentFlow({MemoryAttachmentsService? service})
      : _service = service ?? MemoryAttachmentsService();

  final MemoryAttachmentsService _service;
  final ImagePicker _imagePicker = ImagePicker();

  static String mimeForName(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.m4a') || n.endsWith('.mp4')) return 'audio/mp4';
    if (n.endsWith('.aac')) return 'audio/aac';
    if (n.endsWith('.wav')) return 'audio/wav';
    if (n.endsWith('.ogg')) return 'audio/ogg';
    if (n.endsWith('.webm')) return 'audio/webm';
    if (n.endsWith('.mp3')) return 'audio/mpeg';
    return 'image/jpeg';
  }

  static String errorText(Gate3Localization l10n, ApiResponse<dynamic> r) {
    final m = (r.error?.message ?? '').toUpperCase();
    if (m.contains('FEATURE_DISABLED')) return l10n.attachDisabled;
    if (m.contains('MEMORY_WRITE_NOT_GRANTED')) return l10n.attachConsentNeeded;
    return l10n.attachFailed;
  }

  static void _toast(ScaffoldMessengerState messenger, String text) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(bottom: 96, left: 16, right: 16),
      ),
    );
  }

  Future<_Picked?> _pick(Gate3AttachmentSource source) async {
    try {
      if (source == Gate3AttachmentSource.file) {
        final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
          withData: true,
        );
        if (res == null || res.files.isEmpty) return null;
        final f = res.files.first;
        final bytes = f.bytes;
        if (bytes == null) return null;
        return _Picked(bytes, f.name, mimeForName(f.name));
      }
      final x = await _imagePicker.pickImage(
        source: source == Gate3AttachmentSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: 2200,
        imageQuality: 85,
      );
      if (x == null) return null;
      final bytes = await x.readAsBytes();
      return _Picked(bytes, x.name, mimeForName(x.name));
    } catch (_) {
      return null;
    }
  }

  /// Runs the whole document flow. [onTalk] receives a message to send to the chat when the user chooses to talk about it.
  Future<void> runDocument(
    BuildContext context,
    String lang,
    Gate3AttachmentSource source, {
    required ValueChanged<String> onTalk,
  }) async {
    final l10n = Gate3Localization(lang);
    final messenger = ScaffoldMessenger.of(context);
    final picked = await _pick(source);
    if (picked == null) return;
    // R-174: the wait is an animated ring (no text box); the words are for screen readers only.
    final ring = Gate3WaitRing.show(context, semanticsLabel: l10n.attachReading, caption: l10n.waitCaption);
    late final ApiResponse<MemoryAttachment> done;
    try {
      final up = await _service.upload(
        bytes: picked.bytes,
        filename: picked.name,
        mimeType: picked.mime,
      );
      final uploaded = up.data;
      if (!up.ok || uploaded == null) {
        ring?.hide();
        _toast(messenger, errorText(l10n, up));
        return;
      }
      done = await _service.process(uploaded.id);
    } finally {
      ring?.hide();
    }
    final result = done.data;
    if (!done.ok || result == null) {
      _toast(messenger, errorText(l10n, done));
      return;
    }
    if (!context.mounted) return;
    await _showResult(context, l10n, result, onTalk);
  }

  /// Uploads a recorded voice file, returns the transcript and the voice message's id (or null). The server keeps the sound only while its
  /// retention is on (R-185); the words always stay, and the app links the sent chat turn to this voice (the player in the bubble).
  ///
  /// [inBubble] (R-184 am.6): the voice message is already a bubble in the chat that shows the waiting and the failure itself, so no ring and
  /// no toast are shown here, and the recording stays on the phone (the bubble plays it) until the session ends.
  Future<VoiceDraft?> transcribeVoice(
    BuildContext context,
    String lang,
    String path, {
    bool inBubble = false,
  }) async {
    final l10n = Gate3Localization(lang);
    final messenger = ScaffoldMessenger.of(context);
    final ring = inBubble ? null : Gate3WaitRing.show(context, semanticsLabel: l10n.voiceTranscribing, caption: l10n.waitCaption); // R-174: ring, not a text box
    if (inBubble) VoiceLocalRecordings.keep(path); // registered BEFORE any waiting: a logout during the upload still deletes this recording (Codex P2)
    try {
      final bytes = await File(path).readAsBytes();
      final up = await _service.upload(
        bytes: bytes,
        filename: 'voice.m4a',
        mimeType: mimeForName(path),
      );
      final uploaded = up.data;
      if (!up.ok || uploaded == null) {
        if (!inBubble) _toast(messenger, errorText(l10n, up));
        return null;
      }
      final done = await _service.process(uploaded.id);
      ring?.hide();
      final text = (done.data?.transcript ?? done.data?.summary ?? '').trim();
      // The transcript becomes the user's message; the voice message itself is KEPT (R-185: the words stay in memory, the sound for a while).
      if (!inBubble) {
        try {
          File(path).delete();
        } catch (_) {}
      } // in a bubble the recording stays (already registered above): the bubble plays it; it is deleted when the session ends
      if (!done.ok || text.isEmpty) {
        if (!inBubble) _toast(messenger, l10n.voiceFailed);
        return null;
      }
      return VoiceDraft(text: text, attachmentId: uploaded.id);
    } catch (_) {
      if (!inBubble) _toast(messenger, l10n.voiceFailed);
      return null;
    } finally {
      ring?.hide();
    }
  }

  Future<void> _showResult(
    BuildContext context,
    Gate3Localization l10n,
    MemoryAttachment item,
    ValueChanged<String> onTalk,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final summary = (item.summary ?? '').trim();
    final analysis = (item.analysisText ?? '').trim();
    final pack = (item.analysis?.isPackCard ?? false) ? item.analysis!.pack : null; // R-172: a medicine pack has its own card
    final rawFindings = item.findings?['findings'];
    final findings = <String>[];
    if (rawFindings is List) {
      for (final f in rawFindings.take(12)) {
        if (f is Map) {
          final name = (f['name'] ?? '').toString();
          final value = (f['value'] ?? '').toString();
          final unit = (f['unit'] ?? '').toString();
          if (name.isEmpty) continue;
          findings.add('$name: $value $unit'.trim());
        }
      }
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.gate3PaleOliveBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pack != null ? l10n.attachResultTitleImage : l10n.attachResultTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (pack == null)
                    Text(
                      summary,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  if (analysis.isNotEmpty || pack != null || (item.analysis?.isLabCard ?? false) || (item.analysis?.isRxCard ?? false)) ...[
                    const SizedBox(height: 10),
                    Gate3DocumentCard(analysis: item.analysis, analysisText: analysis, l10n: l10n),
                  ],
                  if (findings.isNotEmpty && !(item.analysis?.isLabCard ?? false)) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.attachFindings,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final line in findings)
                      Text(
                        line,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                  if (pack != null) ...[
                    const SizedBox(height: 10),
                    for (final answer in <(String, String)>[
                      (l10n.packInfoButton, l10n.packInfoMessage(pack.name)),
                      (l10n.packTakeButton, l10n.packTakeMessage(pack.name)),
                      (l10n.packSickButton, l10n.packSickMessage(pack.name)),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              onTalk(answer.$2);
                            },
                            child: Text(answer.$1),
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final r = await _service.confirm(item.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _toast(
                          messenger,
                          r.ok ? l10n.attachRemembered : errorText(l10n, r),
                        );
                        // Step 3 (Javad 2026-11-09): a remembered document with a printed next visit offers to plan it.
                        if (r.ok && item.nextVisitDate != null && context.mounted) {
                          await _offerNextVisit(context, l10n, item, messenger);
                        }
                      },
                      child: Text(l10n.attachRemember),
                    ),
                  ),
                  if (item.nextVisitDate != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.checklist_rounded),
                        label: Text(l10n.attachChecklistButton),
                        onPressed: () => _showChecklist(ctx, l10n),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        onTalk(pack != null ? l10n.packSentMessage(pack.name) : l10n.attachTalkMessage(summary));
                      },
                      child: Text(l10n.attachTalk),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () async {
                        await _service.delete(item.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: Text(l10n.attachDiscard),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Asks whether to put the next visit printed on the document into My plan (backend: accept-next-visit, confirmed documents).
  Future<void> _offerNextVisit(
    BuildContext context,
    Gate3Localization l10n,
    MemoryAttachment item,
    ScaffoldMessengerState messenger,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.attachNextVisitQuestion(item.nextVisitDate ?? '')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.attachNextVisitNo)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.attachNextVisitYes)),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    String? time = item.nextVisitTime;
    if (time == null || time.isEmpty) {
      final picked = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0),
        helpText: l10n.attachNextVisitTimeHelp,
      );
      if (picked == null) return;
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      time = '$hh:$mm';
    }
    final r = await _service.acceptNextVisit(item.id, time: time);
    _toast(messenger, r.ok ? l10n.attachNextVisitAdded : errorText(l10n, r));
  }

  /// The pre-visit checklist: what to bring and say, from the user's own recorded picture.
  Future<void> _showChecklist(BuildContext context, Gate3Localization l10n) async {
    final r = await _service.previsitChecklist();
    if (!context.mounted) return;
    final text = (r.ok ? (r.data ?? '') : '').trim();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.attachChecklistTitle),
        content: SingleChildScrollView(child: Text(text.isEmpty ? errorText(l10n, r) : text)),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );
  }
}
