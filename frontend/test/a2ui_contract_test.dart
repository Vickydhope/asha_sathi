import 'dart:convert';
import 'dart:io';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intake_app/core/theme/app_theme.dart';
import 'package:intake_app/features/intake/presentation/catalog/anc_catalog.dart';

/// Contract test: every batch the Python backend renders (backend/export_fixture.py)
/// must process without A2UI errors and render with the ANC catalog.
void main() {
  // {"hi": [...], "mr": [...], "en": [...]}: one full visit per language.
  final fixture = jsonDecode(
    File('test/fixtures/backend_batches.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final batches = fixture['hi'] as List<dynamic>;

  MessageProcessor<ComponentImplementation> newProcessor(
    List<ActionMessage> actions,
  ) {
    final p = MessageProcessor<ComponentImplementation>(
      catalogs: [ancCatalog()],
      defaultVersion: A2uiProtocolVersion.v1_0,
      unifiedOutbound: true,
      outboundListener: (m) {
        if (m is ActionMessage) actions.add(m);
      },
    );
    addTearDown(p.dispose);
    return p;
  }

  Future<void> pumpSurfaces(
    WidgetTester tester,
    List<SurfaceModel<ComponentImplementation>> surfaces, {
    Size size = const Size(1280, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final s in surfaces)
                  A2uiSurface(key: ObjectKey(s), surface: s),
              ],
            ),
          ),
        ),
      ),
    );
  }

  for (final MapEntry(key: lang, value: visit) in fixture.entries) {
    testWidgets(
      '[$lang] backend A2UI messages validate and render (wide and phone)',
      (tester) async {
        final processor = newProcessor([]);
        final all = visit as List;
        for (final (i, batch) in all.indexed) {
          if (i == all.length - 1) break; // the done card is checked below
          final errors = processor.processMessagesWithErrors(batch);
          expect(
            errors.map((e) => e.toJson()),
            isEmpty,
            reason: '$lang batch $i',
          );
          final surfaces = processor.model.allSurfaces.toList();
          expect(surfaces.map((s) => s.id), contains(panelSurfaceId));
          expect(
            surfaces,
            hasLength(2),
            reason: 'panel + one step/summary surface',
          );
          for (final size in const [Size(1280, 1000), Size(390, 1800)]) {
            await pumpSurfaces(tester, surfaces, size: size);
            expect(
              tester.takeException(),
              isNull,
              reason: 'render $lang batch $i at $size',
            );
          }
        }

        // Final state: summary confirmed, urgent risk (BP 150/100 + headache), records generated.
        await pumpSurfaces(tester, processor.model.allSurfaces.toList());
        expect(find.textContaining('Saved'), findsOneWidget);
        expect(find.textContaining('Urgent'), findsWidgets);
        expect(find.textContaining('Referral slip'), findsOneWidget);
        expect(find.text('150/100'), findsOneWidget);
        // Labels follow the visit language.
        final local = {
          'hi': 'सेव हो गया',
          'mr': 'सेव्ह झाले',
          'en': 'Saved',
        }[lang]!;
        expect(find.textContaining(local), findsOneWidget);
        if (lang != 'hi') {
          expect(find.textContaining('सेव हो गया'), findsNothing);
        }

        final rdm = processor.getRendererDataModel()!;
        final model = (rdm['surfaces'] as Map)['visit_summary'] as Map;
        expect(model['woman_name'], 'Sunita Devi');
        expect((model['risk'] as Map)['level'], 'urgent');

        // After saving: the summary is replaced by "another visit or finish?".
        expect(
          processor.processMessagesWithErrors(all.last).map((e) => e.toJson()),
          isEmpty,
        );
        final surfaces = processor.model.allSurfaces.toList();
        expect(
          surfaces.map((s) => s.id),
          containsAll([panelSurfaceId, 'visit_done']),
        );
        expect(surfaces.map((s) => s.id), isNot(contains('visit_summary')));
        for (final size in const [Size(1280, 1000), Size(390, 1800)]) {
          await pumpSurfaces(tester, surfaces, size: size);
          expect(
            tester.takeException(),
            isNull,
            reason: 'render $lang done card at $size',
          );
        }
        expect(find.textContaining('Yes, another visit'), findsOneWidget);
        expect(find.textContaining('No, finish'), findsOneWidget);
        // The Finish button counts down to the server's auto-close.
        expect(find.text('30s'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('28s'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'tapping a month and Continue sends submit_step with the data model',
    (tester) async {
      final actions = <ActionMessage>[];
      final processor = newProcessor(actions);
      processor.processMessagesWithErrors(batches[0]); // patient picker
      processor.processMessagesWithErrors(
        batches[1],
      ); // mother step (new patient)
      await pumpSurfaces(tester, processor.model.allSurfaces.toList());

      await tester.tap(
        find.descendant(of: find.byType(MonthPicker), matching: find.text('7')),
      );
      await tester.pump();
      expect(find.textContaining('महीना 7'), findsWidgets);

      await tester.ensureVisible(find.text('आगे बढ़ें · Continue'));
      await tester.tap(find.text('आगे बढ़ें · Continue'));
      await tester.pump();
      expect(actions.single.action.name, 'submit_step');
      expect(actions.single.action.context, {'step': 'mother'});
      final step =
          (processor.getRendererDataModel()!['surfaces'] as Map)['step_mother']
              as Map;
      expect(step['pregnancy_month'], 7);
    },
  );

  testWidgets('tapping a patient sends select_patient with her id', (
    tester,
  ) async {
    final actions = <ActionMessage>[];
    final processor = newProcessor(actions);
    processor.processMessagesWithErrors(batches[0]);
    await pumpSurfaces(tester, processor.model.allSurfaces.toList());

    expect(find.text('Rekha Yadav'), findsOneWidget);
    await tester.tap(find.text('Sunita Devi'));
    await tester.pump();
    expect(actions.single.action.name, 'select_patient');
    expect(actions.single.action.context, {'patient_id': 'p-sunita'});
  });

  testWidgets(
    'next visit date: confirm stays disabled until the ASHA picks it',
    (tester) async {
      final actions = <ActionMessage>[];
      final processor = newProcessor(actions);
      for (var i = 0; i <= 6; i++) {
        processor.processMessagesWithErrors(
          batches[i],
        ); // ... up to the summary, no date chosen yet
      }
      await pumpSurfaces(tester, processor.model.allSurfaces.toList());

      final confirm = find.widgetWithText(
        FilledButton,
        'पुष्टि करें और सेव करें · Confirm & save',
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(
        find.textContaining('अभी नहीं चुनी'),
        findsOneWidget,
      ); // "not chosen yet"

      await tester.ensureVisible(find.textContaining('Use this date'));
      await tester.tap(find.textContaining('Use this date'));
      await tester.pump();
      expect(actions.single.action.name, 'set_next_visit');
      final model =
          (processor.getRendererDataModel()!['surfaces']
                  as Map)['visit_summary']
              as Map;
      expect(model['next_visit_date'], model['suggested_next_visit']);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    },
  );
}
