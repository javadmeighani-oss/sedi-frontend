import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/memory/memory_attachment.dart';
import 'package:sedi_app/core/memory/memory_overview.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_localization.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_memory_l10n.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_attachment_flow.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_document_card.dart';

void main() {
  test('attachment metadata parses; bad payloads do not crash', () {
    final a = MemoryAttachment.tryParse({
      'id': 7,
      'kind': 'document',
      'status': 'ready',
      'summary': 'x',
      'findings': {
        'findings': [
          {'name': 'FBS', 'value': '118', 'unit': 'mg/dL'}
        ]
      },
      'confirmed': false,
    });
    expect(a, isNotNull);
    expect(a!.id, 7);
    expect(a.isAudio, isFalse);
    expect(a.findings!['findings'], isA<List>());
    expect(MemoryAttachment.tryParse(null), isNull);
    expect(MemoryAttachment.tryParse({'id': 'nope'}), isNull);
    expect(
      MemoryAttachment.tryParse({'id': 1, 'kind': 'audio', 'status': 'ready'})!
          .isAudio,
      isTrue,
    );
  });

  test('memory overview parses facts and timeline and tolerates garbage', () {
    final o = MemoryOverview.tryParse({
      'consent': true,
      'summary': 's',
      'facts': [
        {'id': 1, 'key': 'health_concerns', 'value': 'diabetes', 'editable': true},
        {'id': 'bad'},
      ],
      'timeline': [
        {'id': 3, 'kind': 'loss', 'title': 't', 'occurred_at': '2026-10-24T10:00:00'},
        'junk',
      ],
    });
    expect(o, isNotNull);
    expect(o!.facts.length, 1);
    expect(o.facts.first.editable, isTrue);
    expect(o.timeline.single.dateLabel, '2026-10-24');
    expect(MemoryOverview.tryParse('x'), isNull);
  });

  test('mime types are derived from the file name', () {
    expect(Gate3AttachmentFlow.mimeForName('a.PDF'), 'application/pdf');
    expect(Gate3AttachmentFlow.mimeForName('a.png'), 'image/png');
    expect(Gate3AttachmentFlow.mimeForName('/tmp/voice.m4a'), 'audio/mp4');
    expect(Gate3AttachmentFlow.mimeForName('scaled_1.jpg'), 'image/jpeg');
  });

  test('memory and attachment strings exist in fa/en/ar and keep the brand spelling', () {
    for (final lang in ['fa', 'en', 'ar']) {
      final l10n = Gate3Localization(lang);
      expect(l10n.memoryOpen, isNotEmpty);
      expect(l10n.attachRemember, isNotEmpty);
      expect(l10n.memoryFactLabel('health_concerns'), isNotEmpty);
      expect(l10n.memoryPageIntro.contains('سدی') || l10n.memoryPageIntro.contains('سدي'), isFalse);
    }
    expect(Gate3Localization('fa').attachTalkMessage('خلاصه'), contains('خلاصه'));
  });

  // ---- R-171 D2: the lab card -------------------------------------------------------------------------------------------------------------------
  final labPayload = {
    'id': 9,
    'kind': 'document',
    'status': 'ready',
    'summary': 'x',
    'analysis': {
      'text': 'plain text',
      'head': '3 test results were read, and 2 are marked out of range in the document.',
      'flagged': [
        {'name': 'LDL', 'value': '160', 'unit': 'mg/dL', 'flag': 'high', 'what': 'the bad cholesterol'},
        {'name': 'Hemoglobin', 'value': '11.2', 'unit': 'g/dL', 'flag': 'low'},
        {'name': 'bogus', 'value': '1', 'unit': '', 'flag': 'normal'},
      ],
      'trends': [
        {'name': 'LDL', 'prev': '180', 'cur': '160', 'unit': 'mg/dL', 'direction': 'down'},
        {'name': '', 'prev': '1', 'cur': '2', 'unit': '', 'direction': 'up'},
      ],
      'notes': ['Review these with your doctor.', '   '],
      'modality': '',
    },
  };

  test('the structured analysis parses, drops garbage and never crashes', () {
    final a = MemoryAttachment.tryParse(labPayload)!.analysis!;
    expect(a.isLabCard, isTrue);
    expect(a.flagged.map((f) => f.name), ['LDL', 'Hemoglobin']);
    expect(a.flagged.first.isHigh, isTrue);
    expect(a.flagged.first.what, 'the bad cholesterol');
    expect(a.flagged.last.what, isNull);
    expect(a.trends.length, 1);
    expect(a.notes, ['Review these with your doctor.']);
    expect(DocumentAnalysis.tryParse('nope'), isNull);
    expect(DocumentAnalysis.tryParse({'flagged': 'x', 'trends': 5})!.isLabCard, isFalse);
    expect(MemoryAttachment.tryParse({'id': 1, 'kind': 'document', 'status': 'ready'})!.analysis, isNull);
  });

  for (final lang in ['fa', 'en', 'ar']) {
    testWidgets('the lab card shows rows, chips, sentences, trends and notes ($lang)', (tester) async {
      final l10n = Gate3Localization(lang);
      final item = MemoryAttachment.tryParse(labPayload)!;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Gate3DocumentCard(analysis: item.analysis, analysisText: item.analysisText ?? '', l10n: l10n),
          ),
        ),
      ));
      expect(find.byKey(const ValueKey('docflag_LDL')), findsOneWidget);
      expect(find.byKey(const ValueKey('docflag_Hemoglobin')), findsOneWidget);
      expect(find.text(l10n.docDirHigh), findsOneWidget);
      expect(find.text(l10n.docDirLow), findsOneWidget);
      expect(find.text('the bad cholesterol'), findsOneWidget);
      expect(find.byKey(const ValueKey('doctrend_LDL')), findsOneWidget);
      expect(find.text('Review these with your doctor.'), findsOneWidget);
      expect(find.text('plain text'), findsNothing);
    });
  }

  testWidgets('a document that is not a lab sheet keeps the plain analysis text', (tester) async {
    final item = MemoryAttachment.tryParse({
      'id': 2,
      'kind': 'document',
      'status': 'ready',
      'analysis': {'text': 'Your mammography report was read.', 'flagged': [], 'trends': [], 'notes': []},
    })!;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Gate3DocumentCard(analysis: item.analysis, analysisText: item.analysisText ?? '', l10n: Gate3Localization('en'))),
    ));
    expect(find.text('Your mammography report was read.'), findsOneWidget);
  });

  test('the lab card strings exist in fa/en/ar', () {
    for (final lang in ['fa', 'en', 'ar']) {
      final l10n = Gate3Localization(lang);
      expect(l10n.docOutOfRange, isNotEmpty);
      expect(l10n.docDirHigh, isNotEmpty);
      expect(l10n.docDirLow, isNotEmpty);
      expect(l10n.docTrendTitle, isNotEmpty);
      for (final d in ['up', 'down', 'same']) {
        expect(l10n.docTrendWord(d), isNotEmpty);
      }
    }
  });

  // ---- R-171 D2b: the prescription card ---------------------------------------------------------------------------------------------------------
  final rxPayload = {
    'id': 11,
    'kind': 'document',
    'status': 'ready',
    'analysis': {
      'text': 'plain rx text',
      'medications': [
        {'name': 'Metformin', 'strength': '500 mg', 'form': 'tablet', 'frequency': 'twice a day', 'duration': '', 'state': 'tracked'},
        {'name': 'Atorvastatin', 'strength': '20 mg', 'frequency': 'at night', 'state': 'new'},
        {'name': '', 'strength': 'x'},
      ],
      'alerts': [
        {'kind': 'duplicate', 'name': 'Metformin', 'text': 'Metformin appears more than once.'},
        {'kind': 'allergy', 'name': 'Penicillin V', 'text': ''},
      ],
      'notes': ['Once you confirm, these are recorded.'],
    },
  };

  test('the prescription analysis parses, drops garbage and detects its card', () {
    final a = MemoryAttachment.tryParse(rxPayload)!.analysis!;
    expect(a.isRxCard, isTrue);
    expect(a.isLabCard, isFalse);
    expect(a.meds.map((m) => m.name), ['Metformin', 'Atorvastatin']);
    expect(a.meds.first.tracked, isTrue);
    expect(a.meds.first.detail, '500 mg \u2022 tablet \u2022 twice a day');
    expect(a.alerts.length, 1);
    final plain = DocumentAnalysis.tryParse({'medications': [{'name': 'Aspirin'}]})!;
    expect(plain.isRxCard, isFalse); // a bare name list keeps the plain text
  });

  for (final lang in ['fa', 'en', 'ar']) {
    testWidgets('the prescription card shows medicines, tracked chip, warning and note ($lang)', (tester) async {
      final l10n = Gate3Localization(lang);
      final item = MemoryAttachment.tryParse(rxPayload)!;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Gate3DocumentCard(analysis: item.analysis, analysisText: item.analysisText ?? '', l10n: l10n),
          ),
        ),
      ));
      expect(find.text(l10n.docRxTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('docmed_0')), findsOneWidget);
      expect(find.byKey(const ValueKey('docmed_1')), findsOneWidget);
      expect(find.text(l10n.docRxTracked), findsOneWidget);
      expect(find.text('Metformin appears more than once.'), findsOneWidget);
      expect(find.text('Once you confirm, these are recorded.'), findsOneWidget);
      expect(find.text('plain rx text'), findsNothing);
    });
  }

  testWidgets('the same medicine printed twice gives two rows with distinct keys (no duplicate-key crash)', (tester) async {
    final item = MemoryAttachment.tryParse({
      'id': 12,
      'kind': 'document',
      'status': 'ready',
      'analysis': {
        'medications': [
          {'name': 'Metformin', 'strength': '500 mg', 'state': 'new'},
          {'name': 'Metformin', 'strength': '500 mg', 'state': 'new'},
        ],
        'alerts': [
          {'kind': 'duplicate', 'name': 'Metformin', 'text': 'listed twice'},
          {'kind': 'duplicate', 'name': 'Metformin', 'text': 'listed twice again'},
        ],
      },
    })!;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: Gate3DocumentCard(analysis: item.analysis, analysisText: '', l10n: Gate3Localization('en')))),
    ));
    expect(find.byKey(const ValueKey('docmed_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('docmed_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('docalert_1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // ---- R-172: a photographed medicine pack ------------------------------------------------------------------------------------------------------------
  Map<String, dynamic> packItem() => {
        'id': 21,
        'kind': 'document',
        'status': 'ready',
        'summary': 'a blister of ibuprofen',
        'analysis': {
          'pack': {
            'name': 'GELOPAIN 400',
            'facts': 'active ingredient: Ibuprofen; strength: 400 mg',
            'intro': 'GELOPAIN 400 is a pain and fever reliever.',
            'question': 'Why did you send this pack?',
          },
          'medications': [
            {'name': 'GELOPAIN 400', 'strength': '400 mg', 'state': ''},
          ],
          'text': 'plain pack text',
        },
      };

  test('a pack payload is read into ONE pack card model and is not a prescription card', () {
    final a = MemoryAttachment.tryParse(packItem())!.analysis!;
    expect(a.isPackCard, isTrue);
    expect(a.pack!.name, 'GELOPAIN 400');
    expect(a.pack!.question, 'Why did you send this pack?');
    expect(a.isRxCard, isFalse); // one medicine row without printed detail must not be drawn as a prescription
  });

  test('a payload without a pack name or with garbage never becomes a pack card', () {
    expect(DocumentAnalysis.tryParse({'pack': {'name': '  '}})!.isPackCard, isFalse);
    expect(DocumentAnalysis.tryParse({'pack': 'x'})!.isPackCard, isFalse);
    expect(DocumentAnalysis.tryParse({})!.isPackCard, isFalse);
  });

  for (final lang in ['fa', 'en', 'ar']) {
    testWidgets('the pack card shows the name, the facts, the introduction and the one question ($lang)', (tester) async {
      final item = MemoryAttachment.tryParse(packItem())!;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: Gate3DocumentCard(analysis: item.analysis, analysisText: item.analysisText ?? '', l10n: Gate3Localization(lang)))),
      ));
      expect(find.text('GELOPAIN 400'), findsOneWidget);
      expect(find.text('active ingredient: Ibuprofen; strength: 400 mg'), findsOneWidget);
      expect(find.text('GELOPAIN 400 is a pain and fever reliever.'), findsOneWidget);
      expect(find.text('Why did you send this pack?'), findsOneWidget);
      expect(find.text('plain pack text'), findsNothing);
    });

    test('the quick answers and the seeds exist in every language and carry the medicine name ($lang)', () {
      final l10n = Gate3Localization(lang);
      for (final text in [l10n.packInfoButton, l10n.packTakeButton, l10n.packSickButton]) {
        expect(text.trim(), isNotEmpty);
      }
      for (final seed in [l10n.packInfoMessage('GELOPAIN 400'), l10n.packTakeMessage('GELOPAIN 400'), l10n.packSickMessage('GELOPAIN 400'), l10n.packSentMessage('GELOPAIN 400')]) {
        expect(seed, contains('GELOPAIN 400'));
      }
    });
  }

  test('the sentence «I do not interpret it medically» is gone from the app texts', () {
    final src = File('lib/features/gate3_interactive/presentation/gate3_memory_l10n.dart').readAsStringSync();
    expect(src.contains('تفسیر پزشکی نمی'), isFalse);
    expect(src.contains('attachNotAdvice'), isFalse);
  });
}
