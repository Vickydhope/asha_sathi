import 'dart:convert';
import 'dart:io';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intake_app/core/theme/app_theme.dart';
import 'package:intake_app/features/intake/domain/entities/intake_session.dart';
import 'package:intake_app/features/intake/presentation/catalog/anc_catalog.dart';
import 'package:intake_app/features/intake/presentation/widgets/live_visit_card.dart';

/// The inline live visit card renders real backend surfaces at desktop and phone widths
/// without overflow, and its End button ends the visit.
void main() {
  final fixture = jsonDecode(
    File('test/fixtures/backend_batches.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  for (final size in const [Size(1280, 1600), Size(390, 2400)]) {
    testWidgets('live card renders mid-visit at ${size.width.toInt()}px', (
      tester,
    ) async {
      final processor = MessageProcessor<ComponentImplementation>(
        catalogs: [ancCatalog()],
        defaultVersion: A2uiProtocolVersion.v1_0,
        unifiedOutbound: true,
        outboundListener: (_) {},
      );
      addTearDown(processor.dispose);
      final batches = fixture['en'] as List;
      for (final b in batches.take(3)) {
        processor.processMessagesWithErrors(b);
      }
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var ended = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: LiveVisitCard(
                session: IntakeSession(
                  status: ConnectionStatus.connected,
                  language: AppLanguage.en,
                  surfaces: processor.model.allSurfaces.toList(),
                  agentCaption: 'Which woman is this visit for?',
                  // The longest label: Sarvam dropped out and LiveKit took over.
                  voiceLabel: 'LiveKit · Ashley (Sarvam unavailable)',
                  voiceFallback: true,
                ),
                onToggleMic: () {},
                onEnd: () => ended = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('LIVE VISIT CAPTURE'), findsOneWidget);
      expect(find.text('00:01'), findsOneWidget);
      expect(
        find.text('LiveKit · Ashley (Sarvam unavailable)'),
        findsOneWidget,
      );
      expect(find.byType(A2uiSurface), findsNWidgets(2));
      await tester.ensureVisible(find.text('End visit'));
      await tester.tap(find.text('End visit'));
      expect(ended, isTrue);
      await tester.pumpWidget(const SizedBox()); // stop the timer
    });
  }
}
