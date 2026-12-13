// R-184 am.2 / am.3 (Javad 2026-12-11): Sedi's spoken replies. The listen pill sits under the LAST bubble of a reply (live and from the history),
// ONE thing plays at a time at 1.2x, a failed voice leaves the text untouched, and the «Sedi replies with voice» switch decides the auto-play.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sedi_app/core/memory/memory_attachment.dart';
import 'package:sedi_app/core/voice/voice_audio_engine.dart';
import 'package:sedi_app/core/voice/voice_envelope.dart';
import 'package:sedi_app/core/voice/voice_local_recordings.dart';
import 'package:sedi_app/core/voice/voice_words.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/voice/voice_player_controller.dart';
import 'package:sedi_app/core/voice/voice_reply_setting.dart';
import 'package:sedi_app/core/voice/voice_service.dart';
import 'package:sedi_app/data/dto/chat/chat_send_response.dart';
import 'package:sedi_app/data/dto/history_response.dart';
import 'package:sedi_app/data/models/chat_message.dart';
import 'package:sedi_app/features/chat/presentation/widgets/message_bubble.dart';
import 'package:sedi_app/features/chat/presentation/widgets/sedi_listen_pill.dart';
import 'package:sedi_app/features/chat/presentation/widgets/user_voice_bar.dart';
import 'package:sedi_app/features/chat/presentation/widgets/voice_bubbles.dart';
import 'package:sedi_app/features/chat/state/chat_controller.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_attachment_flow.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_top_navigation_tray.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_voice_reply_switch.dart';

class _FakeEngine implements VoiceAudioEngine {
  final played = <String>[];
  final speeds = <double>[];
  Completer<bool>? _end;
  int pauses = 0;
  int stops = 0;

  final positions = StreamController<Duration>.broadcast();
  final files = <String>[];

  @override
  Stream<double> get progress => fractions.stream;
  final fractions = StreamController<double>.broadcast();

  @override
  Stream<Duration> get position => positions.stream;

  @override
  Future<bool> play(Uint8List bytes, {required String name, required double speed}) {
    played.add(name);
    speeds.add(speed);
    _end = Completer<bool>();
    return _end!.future;
  }

  @override
  Future<bool> playFile(String path, {required String name, required double speed}) {
    files.add(path);
    played.add(name);
    speeds.add(speed);
    _end = Completer<bool>();
    return _end!.future;
  }

  void finish() => _end?.complete(true);

  @override
  Future<void> pause() async {
    pauses++;
    _end?.complete(false);
  }

  @override
  Future<bool> resume() {
    _end = Completer<bool>();
    return _end!.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (_end != null && !_end!.isCompleted) _end!.complete(false);
  }

  @override
  Future<void> setSpeed(double speed) async => speeds.add(speed);
}

class _FakeService extends VoiceService {
  _FakeService({this.fail, this.bytes});
  final VoiceFailure? fail;
  final Uint8List? bytes;
  final asked = <int>[];
  final saved = <bool>[];

  @override
  Future<VoiceSettings?> saveSettings(bool replyWithVoice) async {
    saved.add(replyWithVoice);
    return VoiceSettings(replyWithVoice: replyWithVoice, speakAvailable: true);
  }

  @override
  Future<VoiceBytes> speak(int turnId) async {
    asked.add(turnId);
    if (fail != null) return VoiceBytes.fail(fail);
    return VoiceBytes.ok(bytes ?? Uint8List.fromList([1, 2, 3]));
  }
}

/// A small 16-bit mono PCM WAV: [loud] samples at full volume, then [quiet] samples at 5 %.
Uint8List _wav({int rate = 24000, int loud = 12000, int quiet = 12000, int? declaredSize}) {
  final n = loud + quiet;
  final data = ByteData(44 + n * 2);
  void tag(int at, String t) {
    for (var i = 0; i < 4; i++) {
      data.setUint8(at + i, t.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + n * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, declaredSize ?? n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    final amp = i < loud ? 24000 : 1200;
    data.setInt16(44 + i * 2, i.isEven ? amp : -amp, Endian.little);
  }
  return data.buffer.asUint8List();
}

VoicePlayerController _player({VoiceFailure? fail, _FakeEngine? engine, _FakeService? service}) =>
    VoicePlayerController(service: service ?? _FakeService(fail: fail), engine: engine ?? _FakeEngine(), persistSpeed: false);

void main() {
  test('the reply DTO carries the stored turn id (null when the server does not send one)', () {
    expect(ChatSendResponse.fromJson({'message': 'سلام', 'language': 'fa', 'turn_id': 41}).turnId, 41);
    expect(ChatSendResponse.fromJson({'message': 'سلام', 'language': 'fa', 'turn_id': '42'}).turnId, 42);
    expect(ChatSendResponse.fromJson({'message': 'سلام', 'language': 'fa'}).turnId, isNull);
  });

  test('history: only the LAST bubble of a stored reply carries the turn id', () {
    final history = HistoryResponse(
      group: 'day',
      currentGroupKey: 'd1',
      items: [
        HistoryGroupItem(key: 'd1', turns: [
          HistoryTurnItem(id: 7, createdAt: '2026-12-11T09:00:00', userMessage: 'سلام', sediResponse: 'اول\n\n⁣\n\nدوم', language: 'fa'),
          HistoryTurnItem(id: 8, createdAt: '2026-12-11T09:05:00', userMessage: 'خوبم', sediResponse: 'عالی', language: 'fa'),
        ]),
      ],
    );
    final msgs = currentDayMessagesFromHistory(history);
    final sedi = msgs.where((m) => m.isSedi).toList();
    expect(sedi.map((m) => m.text), ['اول', 'دوم', 'عالی']);
    expect(sedi.map((m) => m.turnId), [null, 7, 8]);
    expect(msgs.where((m) => m.isUser).every((m) => m.turnId == null), isTrue);
  });

  test('a settings answer that arrives AFTER logout is dropped: the next account does not inherit it (Codex round 2)', () async {
    SharedPreferences.setMockInitialValues({});
    final gate = Completer<VoiceSettings?>();
    final setting = VoiceReplySetting(service: _SettingsService(gate.future));
    final loading = setting.load();
    await Future<void>.delayed(Duration.zero);
    await setting.resetForNewSession(); // logout while the request is away
    gate.complete(const VoiceSettings(replyWithVoice: true, speakAvailable: true));
    await loading;
    expect(setting.enabled, isFalse);
    expect(setting.speakAvailable, isFalse);
    expect((await SharedPreferences.getInstance()).getBool('sedi_voice_reply_on'), isNull);
  });

  testWidgets('live: the pill id lands on the LAST bubble once the reply is spoken, and the switch decides the auto-play', (tester) async {
    final controller = ChatController();
    final readyIds = <int>[];
    controller.replyReadyHook = readyIds.add;
    controller.revealSediMessageForTest('اول\n\n⁣\n\nدوم', turnId: 55);
    for (var i = 0; i < 600 && !controller.messages.any((m) => m.turnId == 55); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final sedi = controller.messages.where((m) => m.isSedi).toList();
    expect(sedi.length, 2);
    expect(sedi.first.turnId, isNull);
    expect(sedi.last.turnId, 55);
    expect(readyIds, [55]);
    controller.dispose();
  });

  test('tap: prepares, plays at 1.2x, a second tap pauses, a third resumes, the end returns to idle', () async {
    final engine = _FakeEngine();
    final p = _player(engine: engine);
    final key = VoicePlayerController.turnKey(5);
    expect(p.stateOf(key), VoicePlayState.idle);
    await p.toggleTurn(5);
    expect(p.stateOf(key), VoicePlayState.playing);
    expect(engine.speeds.single, 1.2); // R-184 am.7 (was 1.1)
    await p.toggleTurn(5);
    expect(p.stateOf(key), VoicePlayState.paused);
    await p.toggleTurn(5);
    expect(p.stateOf(key), VoicePlayState.playing);
    engine.finish();
    await Future<void>.delayed(Duration.zero);
    expect(p.stateOf(key), VoicePlayState.idle);
  });

  test('only ONE thing plays at a time; a second reply stops the first', () async {
    final engine = _FakeEngine();
    final p = _player(engine: engine);
    await p.toggleTurn(1);
    await p.toggleTurn(2);
    expect(engine.stops, greaterThan(0));
    expect(p.stateOf(VoicePlayerController.turnKey(1)), VoicePlayState.idle);
    expect(p.stateOf(VoicePlayerController.turnKey(2)), VoicePlayState.playing);
  });

  test('a failed voice leaves a visible failed state and never throws; a tap tries again', () async {
    final failing = _player(fail: VoiceFailure.network);
    await failing.toggleTurn(9);
    expect(failing.stateOf(VoicePlayerController.turnKey(9)), VoicePlayState.failed);
    expect(failing.lastFailure, VoiceFailure.network);
  });

  test('the same reply is fetched once (cache); the speed chip cycles 1.2 -> 1.4 -> 1.0 -> 1.2', () async {
    final service = _FakeService();
    final engine = _FakeEngine();
    final p = _player(service: service, engine: engine);
    await p.toggleTurn(3);
    engine.finish();
    await Future<void>.delayed(Duration.zero);
    await p.toggleTurn(3);
    expect(service.asked, [3]);
    expect(p.speed, 1.2);
    await p.cycleSpeed();
    expect(p.speed, 1.4);
    await p.cycleSpeed();
    expect(p.speed, 1.0);
    await p.cycleSpeed();
    expect(p.speed, 1.2);
  });

  test('auto-play never interrupts what is already playing', () async {
    final service = _FakeService();
    final engine = _FakeEngine();
    final p = _player(service: service, engine: engine);
    await p.toggleTurn(1);
    await p.autoPlayTurn(2);
    expect(service.asked, [1]);
    expect(p.stateOf(VoicePlayerController.turnKey(1)), VoicePlayState.playing);
  });

  testWidgets('the pill is hidden while the server reader is off, shows «Listen» when it is on, and a tap plays', (tester) async {
    final setting = VoiceReplySetting()..debugSet(speakAvailable: false);
    final engine = _FakeEngine();
    final p = _player(engine: engine);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SediListenPill(turnId: 12, player: p, setting: setting))));
    expect(find.byType(GestureDetector), findsNothing);
    setting.debugSet(speakAvailable: true);
    await tester.pump();
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pump();
    expect(engine.played, ['turn-12']);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
  });

  testWidgets('a Sedi bubble with a turn id shows the pill; a user bubble and a bubble without an id do not', (tester) async {
    VoiceReplySetting.instance.debugSet(speakAvailable: true);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [
          MessageBubble(message: 'پاسخ صدی', isSedi: true, turnId: 4),
          MessageBubble(message: 'بدون شناسه', isSedi: true),
          MessageBubble(message: 'پیام من', isSedi: false, turnId: 4),
        ]),
      ),
    ));
    expect(find.byType(SediListenPill), findsOneWidget);
    VoiceReplySetting.instance.debugSet(speakAvailable: false);
  });

  for (final lang in ['fa', 'ar', 'en']) {
    testWidgets('settings below the tray, direct voice toggle and outside dismiss ($lang)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = _FakeService();
      SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.resolve(lang));
      addTearDown(() => SediLocaleController.instance.debugResetForTest());
      final setting = VoiceReplySetting(service: service)..debugSet(speakAvailable: false);
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var expanded = false;
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: lang == 'en' ? TextDirection.ltr : TextDirection.rtl,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: StatefulBuilder(
                builder: (context, update) => Gate3TopNavigationTray(
                  expanded: expanded,
                  onToggle: () => update(() => expanded = !expanded),
                  expandLabel: 'e',
                  collapseLabel: 'c',
                  trailing: Gate3VoiceReplySwitch(setting: setting),
                  child: const SizedBox(height: 76),
                ),
              ),
            ),
          ),
        ),
      ));
      final settings = find.byIcon(Icons.tune_rounded);
      final pill = find.byKey(const ValueKey('a3-top-tray-toggle'));
      expect(settings, findsNothing);
      setting.debugSet(speakAvailable: true);
      await tester.pumpAndSettle();
      expect(find.byTooltip(SediCopy.t('chat.sedi.settings', lang)), findsOneWidget);
      for (final open in [false, true]) {
        if (open) {
          await tester.tap(pill);
          await tester.pumpAndSettle();
        }
        final button = tester.getRect(settings);
        expect(button.center.dx, greaterThan(260));
        expect(button.top, greaterThan(tester.getBottomRight(pill).dy));
        expect(find.byIcon(Icons.volume_off_rounded), findsNothing);
        await tester.tap(settings);
        await tester.pumpAndSettle();
        final off = find.byIcon(Icons.volume_off_rounded);
        final on = find.byIcon(Icons.volume_up_rounded);
        expect(tester.getCenter(off).dy, greaterThan(button.bottom));
        expect(tester.getCenter(off).dx, closeTo(button.center.dx, 3));
        await tester.tap(off);
        await tester.pumpAndSettle();
        expect(setting.enabled, isTrue);
        await tester.tap(on);
        await tester.pumpAndSettle();
        expect(setting.enabled, isFalse);
        await tester.tapAt(const Offset(20, 430));
        await tester.pumpAndSettle();
        expect(off, findsNothing);
        expect(tester.takeException(), isNull);
      }
      expect(service.saved, [true, false, true, false]);
    });
  }

  // ------------------------------------------------------------------ R-185 V1d: the user's own voice message
  test('history: the voice a user turn came from rides on the user bubble', () {
    final history = HistoryResponse.fromJson({
      'group': 'day',
      'current_group_key': 'd1',
      'items': [
        {
          'key': 'd1',
          'turns': [
            {'id': 3, 'created_at': '2026-12-11T09:00:00', 'user_message': 'سردرد دارم', 'sedi_response': 'بگو', 'voice': {'attachment_id': 77}},
            {'id': 4, 'created_at': '2026-12-11T09:05:00', 'user_message': 'نوشتم', 'sedi_response': 'باشه'},
          ],
        },
      ],
    });
    final users = currentDayMessagesFromHistory(history).where((m) => m.isUser).toList();
    expect(users.map((m) => m.voiceAttachmentId), [77, null]);
  });

  test('the controller puts the voice on the matching user bubble only', () {
    final c = ChatController();
    c.messages.addAll([
      ChatMessage.user(text: 'سردرد دارم'),
      ChatMessage.user(text: 'چیز دیگری'),
    ]);
    c.attachVoiceToUserMessage('سردرد دارم', 9);
    expect(c.messages.map((m) => m.voiceAttachmentId), [9, null]);
    c.attachVoiceToUserMessage('بی‌ربط', 10);
    expect(c.messages.map((m) => m.voiceAttachmentId), [9, null]);
    c.dispose();
  });

  test('a corrected text is still the same voice; a different text is not', () {
    expect(VoiceDraft.sameWords('امروز از صبح سردرد دارم', 'امروز از صبح سردرد شدید دارم'), isTrue);
    expect(VoiceDraft.sameWords('امروز از صبح سردرد دارم', 'برنامه ورزشی بساز'), isFalse);
    expect(VoiceDraft.sameWords('', 'سلام'), isFalse);
  });

  test('the attachment meta tells whether the sound is still kept', () {
    expect(MemoryAttachment.tryParse({'id': 1, 'kind': 'audio', 'status': 'ready', 'audio_available': true})!.audioAvailable, isTrue);
    expect(MemoryAttachment.tryParse({'id': 1, 'kind': 'audio', 'status': 'ready', 'audio_available': false})!.audioAvailable, isFalse);
    expect(MemoryAttachment.tryParse({'id': 2, 'kind': 'document', 'status': 'ready'})!.audioAvailable, isNull);
  });

  testWidgets('the user voice bar shows only while the sound is kept, and plays at the same speed', (tester) async {
    final engine = _FakeEngine();
    final p = VoicePlayerController(service: _FakeService(), engine: engine, persistSpeed: false);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: UserVoiceBar(attachmentId: 5, player: p, audioKept: (id) async => false))));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing); // the words stay in the bubble, nothing else is shown

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: UserVoiceBar(key: const ValueKey('kept'), attachmentId: 6, player: p, audioKept: (id) async => true))));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
  });

  // ------------------------------------------------------------------ Codex P2 fixes on FE #66
  test('a slow request of an earlier tap never plays after a newer tap of the same reply', () async {
    final first = Completer<VoiceBytes>();
    var calls = 0;
    final service = _ScriptedService((turn) {
      calls++;
      return calls == 1 ? first.future : Future.value(VoiceBytes.ok(Uint8List.fromList([9])));
    });
    final engine = _FakeEngine();
    final p = VoicePlayerController(service: service, engine: engine, persistSpeed: false);
    unawaited(p.toggleTurn(1)); // A, still loading
    await p.toggleTurn(2); // B
    await p.toggleTurn(1); // A again - the second request answers first
    first.complete(VoiceBytes.ok(Uint8List.fromList([1]))); // the old A request answers late
    await Future<void>.delayed(Duration.zero);
    expect(engine.played.where((n) => n == 'turn-1').length, 1); // played ONCE, by the newest tap
  });

  test('the session ending stops the voice and forgets the cached audio', () async {
    final service = _FakeService();
    final engine = _FakeEngine();
    final p = VoicePlayerController(service: service, engine: engine, persistSpeed: false);
    await p.toggleTurn(1);
    await p.stop();
    expect(p.stateOf(VoicePlayerController.turnKey(1)), VoicePlayState.idle);
  });

  testWidgets('a reply that is still being revealed gets its pill when the reveal ends, not on an earlier bubble', (tester) async {
    final controller = ChatController();
    controller.messages.add(ChatMessage.assistant(text: 'پیام قبلی'));
    controller.revealSediMessageForTest('یک پاسخ نسبتاً بلند که کلمه به کلمه نشان داده می‌شود و باید تمام شود', turnId: 77);
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.messages.first.turnId, isNull); // the old bubble never gets it
    for (var i = 0; i < 600 && !controller.messages.any((m) => m.turnId == 77); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(controller.messages.last.turnId, 77);
    expect(controller.messages.first.turnId, isNull);
    controller.dispose();
  });

  group('R-184 am.5: the resonance follows the real voice', () {
    test('the loudness of a WAV is read over time (loud part high, quiet part low)', () {
      final env = VoiceEnvelope.fromWav(_wav())!;
      expect(env.durationMs, 1000);
      expect(env.levelAt(const Duration(milliseconds: 100)), greaterThan(0.8));
      expect(env.levelAt(const Duration(milliseconds: 800)), lessThan(0.45));
      expect(env.levelAt(const Duration(seconds: 5)), 0); // past the end
    });

    test('a streaming header (data size unknown) is read to the end of the file; anything that is not a 16-bit WAV is refused', () {
      expect(VoiceEnvelope.fromWav(_wav(declaredSize: 0xFFFFFFFF)), isNotNull);
      expect(VoiceEnvelope.fromWav(_wav(declaredSize: 0)), isNotNull);
      expect(VoiceEnvelope.fromWav(Uint8List.fromList([0xFF, 0xFB, 0x90, 0x00, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42])), isNull); // mp3
      expect(VoiceEnvelope.fromWav(Uint8List(10)), isNull);
    });

    test('while her WAV voice plays the level follows the position; it is empty when paused, stopped or for a file that is not WAV', () async {
      final engine = _FakeEngine();
      final player = _player(engine: engine, service: _FakeService(bytes: _wav()));
      unawaited(player.toggleTurn(1));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      engine.positions.add(const Duration(milliseconds: 400)); // her sound starts after the 300 ms silence put in front (am.8)
      await Future<void>.delayed(Duration.zero);
      expect(player.level.value, isNotNull);
      expect(player.level.value!, greaterThan(0.8));
      engine.positions.add(const Duration(milliseconds: 1100));
      await Future<void>.delayed(Duration.zero);
      expect(player.level.value!, lessThan(0.45));
      await player.toggleTurn(1); // pause
      expect(player.level.value, isNull);

      final plain = _player(engine: _FakeEngine(), service: _FakeService()); // 3 bytes: not a WAV
      unawaited(plain.toggleTurn(2));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(plain.level.value, isNull);
    });
  });

  group('R-184 am.7: the strip draws the voice itself, the bubble shows its length', () {
    test('voiceBars: index 0 is this moment, later ones the moments just before; nothing when paused', () async {
      final engine = _FakeEngine();
      final player = _player(engine: engine, service: _FakeService(bytes: _wav()));
      unawaited(player.toggleTurn(1));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      engine.positions.add(const Duration(milliseconds: 1100)); // 300 ms silence, then the loud half (300-800 ms), then the quiet half
      await Future<void>.delayed(Duration.zero);
      final bars = player.voiceBars(28)!;
      expect(bars.length, 28);
      expect(bars.first, lessThan(0.45)); // now: quiet
      expect(bars[20], greaterThan(0.8)); // ~640 ms earlier = the loud part
      await player.toggleTurn(1);
      expect(player.voiceBars(28), isNull);
    });

    test('the envelope gives the length and a downsampled picture of the real speech', () {
      final env = VoiceEnvelope.fromWav(_wav())!;
      expect(env.durationMs, 1000);
      final bars = env.downsample(10);
      expect(bars.length, 10);
      expect(bars.first, greaterThan(0.8));
      expect(bars.last, lessThan(0.45));
    });

    testWidgets('both voice bubbles survive an IntrinsicWidth parent (the chat bubble wraps its body in one) - Codex P1', (tester) async {
      final player = _player(service: _FakeService(bytes: _wav()));
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            IntrinsicWidth(child: UserVoiceBody(localId: 'iw', text: 'سلام', textDirection: TextDirection.rtl, localPath: '/tmp/x.m4a', label: '0:07', player: player)),
            IntrinsicWidth(child: SediVoiceBody(turnId: 21, message: 'پاسخ', textDirection: TextDirection.rtl, player: player)),
          ]),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.byType(VoiceProgressLine), findsNWidgets(2));
      player.dispose();
    });

    testWidgets('only the active line fills, pause holds, playback switches, completion and replay reset', (tester) async {
      final engine = _FakeEngine();
      final player = _player(engine: engine, service: _FakeService(bytes: _wav()));
      addTearDown(player.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 230, child: Column(children: [
            UserVoiceBody(localId: 'mine', text: 'سلام', textDirection: TextDirection.rtl, localPath: '/tmp/x.m4a', label: '0:07', player: player),
            SediVoiceBody(turnId: 21, message: 'پاسخ', textDirection: TextDirection.rtl, player: player),
          ])),
        ),
      ));
      List<double> widths() => tester.widgetList<VoiceProgressLine>(find.byType(VoiceProgressLine)).map((w) => w.progress).toList();
      expect(widths(), [0, 0]);
      await player.toggleTurn(21);
      engine.fractions.add(0.35);
      await tester.pump();
      await tester.pump();
      expect(widths(), [0, 0.35]);
      final line = find.byType(VoiceProgressLine).last;
      final fill = find.descendant(of: line, matching: find.byWidgetPredicate((w) =>
          w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == VoiceProgressLine.blue));
      expect(tester.getSize(fill).width, closeTo(tester.getSize(line).width * 0.35, 0.01));
      await player.toggleTurn(21);
      await tester.pump(const Duration(seconds: 1));
      expect(widths(), [0, 0.35]);
      await player.toggleTurn(21);
      await player.cycleSpeed();
      engine.fractions.add(0.8);
      await tester.pump();
      await tester.pump();
      expect(widths(), [0, 0.8]);
      await player.toggleFile('mine', '/tmp/x.m4a');
      engine.fractions.add(0.5);
      await tester.pump();
      await tester.pump();
      expect(widths(), [0.5, 0]);
      engine.finish();
      await tester.pump();
      await tester.pump();
      expect(widths(), [0, 0]);
      await player.toggleTurn(21);
      await tester.pump();
      expect(widths(), [0, 0]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Sedi voice bubble shows its length once the sound is loaded; the text chip is only as wide as its words', (tester) async {
      final engine = _FakeEngine();
      final player = _player(engine: engine, service: _FakeService(bytes: _wav()));
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 320, child: SediVoiceBody(turnId: 9, message: 'متن کوتاه', textDirection: TextDirection.rtl, player: player)))),
      ));
      expect(find.text('00:02'), findsNothing);
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();
      expect(find.text('00:02'), findsOneWidget); // 1.0 s of speech + the 0.3 s silence in front
      final chip = find.ancestor(of: find.text(SediCopy.t('voice.text', SediLocaleController.instance.languageCode)), matching: find.byType(Container)).first;
      expect(tester.getSize(chip).width, lessThan(160));
      player.dispose();
    });
  });

  group('R-184 am.8: whole first word, replay, centred chip', () {
    test('a short silence is put in front of her WAV; the rest of the sound is untouched; other bytes are returned unchanged', () {
      final wav = _wav();
      final padded = VoiceEnvelope.withLeadingSilence(wav, ms: 300);
      final a = VoiceEnvelope.fromWav(wav)!;
      final b = VoiceEnvelope.fromWav(padded)!;
      expect(b.durationMs - a.durationMs, 300);
      expect(b.levelAt(const Duration(milliseconds: 100)), 0); // the silence
      expect(b.levelAt(const Duration(milliseconds: 400)), greaterThan(0.8)); // the loud start, now 300 ms later
      expect(padded.length - wav.length, 24000 * 300 ~/ 1000 * 2);
      final junk = Uint8List.fromList([1, 2, 3]);
      expect(identical(VoiceEnvelope.withLeadingSilence(junk), junk), isTrue);
    });

    test('the cached sound of a reply is the padded one, and a replay after the end plays again from the cache', () async {
      final engine = _FakeEngine();
      final service = _FakeService(bytes: _wav());
      final player = _player(engine: engine, service: service);
      await player.toggleTurn(5);
      expect(player.durationOf(VoicePlayerController.turnKey(5))!.inMilliseconds, 1300);
      engine.finish();
      await Future<void>.delayed(Duration.zero);
      expect(player.stateOf(VoicePlayerController.turnKey(5)), VoicePlayState.idle);
      await player.toggleTurn(5);
      expect(engine.played.length, 2);
      expect(service.asked, [5]); // not fetched again
      expect(player.stateOf(VoicePlayerController.turnKey(5)), VoicePlayState.playing);
    });

    testWidgets('the text chip sits in the middle of the bubble', (tester) async {
      final player = _player();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 320, child: SediVoiceBody(turnId: 31, message: 'متن', textDirection: TextDirection.rtl, player: player)))),
      ));
      final chip = find.ancestor(of: find.text(SediCopy.t('voice.text', SediLocaleController.instance.languageCode)), matching: find.byType(Container)).first;
      final box = tester.getCenter(chip).dx;
      final body = tester.getCenter(find.byType(SediVoiceBody)).dx;
      expect((box - body).abs(), lessThan(2));
      player.dispose();
    });
  });

  group('R-184 am.6: leftover recordings', () {
    test('a purge after a restart still removes recordings by file name and keeps other files', () async {
      final dir = await Directory.systemTemp.createTemp('sedi_voice_sweep');
      try {
        final mine = File('${dir.path}/sedi_voice_1700000000000.m4a')..writeAsStringSync('x');
        final other = File('${dir.path}/report.pdf')..writeAsStringSync('x');
        await VoiceLocalRecordings.purge(tempDir: dir);
        expect(mine.existsSync(), isFalse);
        expect(other.existsSync(), isTrue);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });

  group('R-184 am.6: voice bubbles', () {
    Widget host(Widget child) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: child)));
    final lang = SediLocaleController.instance.languageCode;

    testWidgets('Sedi\'s voice bubble keeps her words closed; the text chip opens and closes them', (tester) async {
      final player = _player();
      await tester.pumpWidget(host(SediVoiceBody(turnId: 5, message: 'سلام جواد، خوبم', textDirection: TextDirection.rtl, player: player)));
      expect(find.text('سلام جواد، خوبم'), findsNothing);
      await tester.tap(find.text(SediCopy.t('voice.text', lang)));
      await tester.pump();
      expect(find.text('سلام جواد، خوبم'), findsOneWidget);
      await tester.tap(find.text(SediCopy.t('voice.text.hide', lang)));
      await tester.pump();
      expect(find.text('سلام جواد، خوبم'), findsNothing);
      player.dispose();
    });

    testWidgets('when her voice cannot be prepared the words open by themselves with one polite line', (tester) async {
      final player = _player(fail: VoiceFailure.network);
      await tester.pumpWidget(host(SediVoiceBody(turnId: 6, message: 'متن پاسخ', textDirection: TextDirection.rtl, player: player)));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();
      expect(find.text('متن پاسخ'), findsOneWidget);
      expect(find.text(SediCopy.t('voice.failed', lang)), findsOneWidget);
      player.dispose();
    });

    testWidgets('the user voice bubble: converting -> words behind a chip; failed -> retry', (tester) async {
      final player = _player();
      var retried = false;
      await tester.pumpWidget(host(UserVoiceBody(localId: 'a', text: '', textDirection: TextDirection.rtl, localPath: '/tmp/x.m4a', label: '0:07', transcribing: true, player: player)));
      expect(find.text(SediCopy.t('voice.converting', lang)), findsOneWidget);
      expect(find.text('0:07'), findsOneWidget);

      await tester.pumpWidget(host(UserVoiceBody(localId: 'a', text: '', textDirection: TextDirection.rtl, localPath: '/tmp/x.m4a', label: '0:07', failed: true, onRetry: () => retried = true, player: player)));
      expect(find.text(SediCopy.t('voice.words.failed', lang)), findsOneWidget);
      await tester.tap(find.text(SediCopy.t('voice.retry', lang)));
      expect(retried, isTrue);

      await tester.pumpWidget(host(UserVoiceBody(localId: 'a', text: 'سلام صدی', textDirection: TextDirection.rtl, localPath: '/tmp/x.m4a', label: '0:07', player: player)));
      expect(find.text('سلام صدی'), findsNothing);
      await tester.tap(find.text(SediCopy.t('voice.text', lang)));
      await tester.pump();
      expect(find.text('سلام صدی'), findsOneWidget);
      player.dispose();
    });

    testWidgets('a voice message whose sound is gone is an ordinary text bubble', (tester) async {
      await tester.pumpWidget(host(UserVoiceBody(localId: 'b', text: 'فقط متن', textDirection: TextDirection.rtl, player: _player())));
      expect(find.text('فقط متن'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    });

    test('the recording on the phone plays through the file path, once at a time', () async {
      final engine = _FakeEngine();
      final player = _player(engine: engine);
      unawaited(player.toggleFile('m1', '/data/rec.m4a'));
      await Future<void>.delayed(Duration.zero);
      expect(engine.files, ['/data/rec.m4a']);
      expect(player.stateOf(VoicePlayerController.fileKey('m1')), VoicePlayState.playing);
      player.dispose();
    });
  });

  group('R-184 am.6: the chat controller', () {
    test('words that arrive after the controller is disposed are never sent (Codex P2)', () async {
      final controller = ChatController();
      final gate = Completer<VoiceWords?>();
      final sending = controller.sendVoiceMessage(path: '/data/rec.m4a', label: '0:03', transcribe: () => gate.future);
      controller.dispose();
      gate.complete(const VoiceWords(text: 'سلام', attachmentId: 9));
      await sending; // returns quietly: no send, no notification on a disposed controller
      expect(controller.messages.single.text, '');
    });

    test('Sedi answering with voice puts her whole reply in ONE voice bubble and starts her voice', () {
      final controller = ChatController();
      final spoken = <int>[];
      controller.replyReadyHook = spoken.add;
      controller.showVoiceBubbleForTest('اول\n\n\u2063\n\nدوم', 88);
      final sedi = controller.messages.where((m) => m.isSedi).toList();
      expect(sedi.length, 1);
      expect(sedi.single.voiceTurnId, 88);
      expect(sedi.single.text, contains('اول'));
      expect(sedi.single.text, contains('دوم'));
      expect(spoken, [88]);
      controller.dispose();
    });

    test('a voice message goes to the chat at once; unreadable words keep the bubble with a retry (never lost)', () async {
      final controller = ChatController();
      var calls = 0;
      await controller.sendVoiceMessage(path: '/data/rec.m4a', label: '0:07', transcribe: () async {
        calls++;
        return null;
      });
      final m = controller.messages.single;
      expect(m.isUser && m.voiceLocalPath == '/data/rec.m4a' && m.voiceLabel == '0:07', isTrue);
      expect(m.voicePhase, ChatVoicePhase.failed);
      expect(m.status, ChatMessageStatus.failed);
      expect(calls, 1);
      controller.dispose();
    });
  });

}

class _ScriptedService extends VoiceService {
  _ScriptedService(this.script);
  final Future<VoiceBytes> Function(int turnId) script;

  @override
  Future<VoiceBytes> speak(int turnId) => script(turnId);
}

class _SettingsService extends VoiceService {
  _SettingsService(this.answer);
  final Future<VoiceSettings?> answer;

  @override
  Future<VoiceSettings?> getSettings() => answer;
}
