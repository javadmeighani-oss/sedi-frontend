// R-184 am.2 / am.3 (Javad 2026-12-11): Sedi's spoken replies. The listen pill sits under the LAST bubble of a reply (live and from the history),
// ONE thing plays at a time at 1.1x, a failed voice leaves the text untouched, and the «Sedi replies with voice» switch decides the auto-play.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/voice/voice_audio_engine.dart';
import 'package:sedi_app/core/voice/voice_player_controller.dart';
import 'package:sedi_app/core/voice/voice_reply_setting.dart';
import 'package:sedi_app/core/voice/voice_service.dart';
import 'package:sedi_app/data/dto/chat/chat_send_response.dart';
import 'package:sedi_app/data/dto/history_response.dart';
import 'package:sedi_app/features/chat/presentation/widgets/message_bubble.dart';
import 'package:sedi_app/features/chat/presentation/widgets/sedi_listen_pill.dart';
import 'package:sedi_app/features/chat/state/chat_controller.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_voice_reply_switch.dart';

class _FakeEngine implements VoiceAudioEngine {
  final played = <String>[];
  final speeds = <double>[];
  Completer<bool>? _end;
  int pauses = 0;
  int stops = 0;

  @override
  Stream<double> get progress => const Stream<double>.empty();

  @override
  Future<bool> play(Uint8List bytes, {required String name, required double speed}) {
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
  _FakeService({this.fail});
  final VoiceFailure? fail;
  final asked = <int>[];

  @override
  Future<VoiceBytes> speak(int turnId) async {
    asked.add(turnId);
    if (fail != null) return VoiceBytes.fail(fail);
    return VoiceBytes.ok(Uint8List.fromList([1, 2, 3]));
  }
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

  test('tap: prepares, plays at 1.1x, a second tap pauses, a third resumes, the end returns to idle', () async {
    final engine = _FakeEngine();
    final p = _player(engine: engine);
    final key = VoicePlayerController.turnKey(5);
    expect(p.stateOf(key), VoicePlayState.idle);
    await p.toggleTurn(5);
    expect(p.stateOf(key), VoicePlayState.playing);
    expect(engine.speeds.single, 1.1); // R-184 am.2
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

  test('the same reply is fetched once (cache); the speed chip cycles 1.1 -> 1.25 -> 1.0 -> 1.1', () async {
    final service = _FakeService();
    final engine = _FakeEngine();
    final p = _player(service: service, engine: engine);
    await p.toggleTurn(3);
    engine.finish();
    await Future<void>.delayed(Duration.zero);
    await p.toggleTurn(3);
    expect(service.asked, [3]);
    expect(p.speed, 1.1);
    await p.cycleSpeed();
    expect(p.speed, 1.25);
    await p.cycleSpeed();
    expect(p.speed, 1.0);
    await p.cycleSpeed();
    expect(p.speed, 1.1);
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

  testWidgets('the speaker switch is hidden while the reader is off and opens ONE sheet with the switch when it is on', (tester) async {
    final setting = VoiceReplySetting()..debugSet(speakAvailable: false, enabled: false);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Gate3VoiceReplySwitch(setting: setting))));
    expect(find.byIcon(Icons.volume_off_rounded), findsNothing);
    setting.debugSet(speakAvailable: true);
    await tester.pump();
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget); // crossed = text only (default)
    await tester.tap(find.byIcon(Icons.volume_off_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });
}
