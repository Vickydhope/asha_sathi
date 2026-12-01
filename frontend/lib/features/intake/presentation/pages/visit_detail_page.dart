// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/intake_session.dart';
import '../../domain/entities/visit_history.dart';
import '../../domain/repositories/visit_history_repository.dart';
import '../bloc/intake_bloc.dart';
import '../catalog/anc_catalog.dart';
import '../l10n.dart';
import 'connect_page.dart' show shortDate;
import 'patient_page.dart';

/// Read-only pop-up for one saved visit, over the start page.
/// [showHistory]: offer "All her visits" (off when opened from her timeline).
Future<void> showVisitDetail(
  BuildContext context,
  String visitId, {
  bool showHistory = true,
}) => showDialog<void>(
  context: context,
  barrierColor: AppPalette.of(context).ink.withValues(alpha: 0.35),
  builder: (_) => VisitDetailPage(visitId: visitId, showHistory: showHistory),
);

/// Read-only view of one saved visit.
class VisitDetailPage extends StatefulWidget {
  const VisitDetailPage({
    super.key,
    required this.visitId,
    this.showHistory = true,
  });
  final String visitId;
  final bool showHistory;

  @override
  State<VisitDetailPage> createState() => _VisitDetailPageState();
}

class _VisitDetailPageState extends State<VisitDetailPage> {
  late final Future<VisitDetail> _visit = getIt<VisitHistoryRepository>()
      .visit(widget.visitId)
      .then((r) => r.fold((f) => throw f, (v) => v));

  @override
  Widget build(BuildContext context) {
    final lang = context.select<IntakeBloc, AppLanguage>(
      (b) => b.state.language,
    );
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      lang.bi('visit_details'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(backgroundColor: p.background),
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: p.muted),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: FutureBuilder<VisitDetail>(
                    future: _visit,
                    builder: (context, snap) => switch (snap) {
                      AsyncSnapshot(hasError: true, :final error) => Text(
                        '$error',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      AsyncSnapshot(hasData: true, :final data) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Detail(visit: data!, lang: lang),
                          if (widget.showHistory &&
                              data.summary.patientId.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: () => showPatientProfile(
                                  context,
                                  data.summary.patientId,
                                ),
                                icon: const Icon(Icons.timeline_rounded),
                                label: Text(lang.tr('her_visits')),
                              ),
                            ),
                          ],
                        ],
                      ),
                      _ => const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.visit, required this.lang});
  final VisitDetail visit;
  final AppLanguage lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final s = visit.summary;
    final sub = [
      if (visit.age != null) '${visit.age} ${lang.tr('years')}',
      if (s.month != null) '${lang.tr('month')} ${s.month}',
      if (visit.checkups != null) '${lang.tr('checkups')} ${visit.checkups}',
      if (s.village.isNotEmpty) s.village,
    ].join(' · ');
    Widget tile(
      String label,
      String? value, {
      String unit = '',
      bool alert = false,
    }) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: alert
            ? theme.colorScheme.errorContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: p.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value == null ? '—' : '$value$unit',
            style: theme.textTheme.titleLarge?.copyWith(
              color: alert ? theme.colorScheme.onErrorContainer : null,
            ),
          ),
        ],
      ),
    );
    final sys = int.tryParse(visit.bp?.split('/').first ?? '') ?? 0;
    final dia = int.tryParse(visit.bp?.split('/').last ?? '') ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.patientName, style: theme.textTheme.headlineSmall),
                      if (sub.isNotEmpty)
                        Text(
                          sub,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      Text(
                        '${shortDate(s.date)} ${s.date.year}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                RiskPill(level: s.riskLevel, label: lang.tr(s.riskLevel)),
              ],
            ),
            const SizedBox(height: 18),
            RiskBanner(
              risk: {
                'level': s.riskLevel,
                'reasons': visit.riskReasons,
                'action': visit.riskAction,
              },
              labels: Labels({
                'risk_urgent': lang.bi('urgent'),
                'risk_high': lang.bi('high'),
                'risk_normal': lang.bi('normal'),
              }),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                final w = (c.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: w,
                      child: tile(
                        'BP',
                        visit.bp,
                        alert: sys >= 140 || dia >= 90,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: tile(
                        'Hb',
                        visit.hb == null ? null : '${visit.hb}',
                        unit: ' g/dL',
                        alert: (visit.hb ?? 99) < 11,
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: tile(
                        lang.tr('weight'),
                        visit.weightKg == null ? null : '${visit.weightKg}',
                        unit: ' kg',
                      ),
                    ),
                    SizedBox(
                      width: w,
                      child: tile(
                        lang.tr('medicines'),
                        visit.medicines.isEmpty ? null : visit.medicines,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            Text(lang.bi('danger_signs'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            if (visit.dangerSigns.isEmpty)
              Text(lang.tr('none'), style: TextStyle(color: p.muted))
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in visit.dangerSigns)
                    Chip(
                      label: Text(d),
                      backgroundColor: theme.colorScheme.errorContainer,
                      labelStyle: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                      side: BorderSide.none,
                    ),
                ],
              ),
            if (visit.deliveryPlace != null &&
                visit.deliveryPlace!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('${lang.tr('delivery')}: ${visit.deliveryPlace}'),
            ],
            const Divider(height: 32),
            Row(
              children: [
                Icon(
                  Icons.event_rounded,
                  color: theme.colorScheme.riskColor(s.riskLevel),
                ),
                const SizedBox(width: 8),
                Text(
                  '${lang.tr('next_due')}: ${shortDate(s.nextVisit)} ${s.nextVisit.year}',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(lang.bi('paperwork'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            for (final r in visit.records)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(Icons.task_alt_rounded, size: 18, color: p.success),
                    const SizedBox(width: 8),
                    Expanded(child: Text(r)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
