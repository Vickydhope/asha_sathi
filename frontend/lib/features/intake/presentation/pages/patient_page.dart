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
import 'connect_page.dart' show shortDate, startVisitFor;
import 'visit_detail_page.dart';

/// Read-only pop-up: one woman and all her visits on a timeline, over the start page.
Future<void> showPatientProfile(BuildContext context, String patientId) =>
    showDialog<void>(
      context: context,
      barrierColor: AppPalette.of(context).ink.withValues(alpha: 0.35),
      builder: (_) => PatientPage(patientId: patientId),
    );

class PatientPage extends StatefulWidget {
  const PatientPage({super.key, required this.patientId});
  final String patientId;

  @override
  State<PatientPage> createState() => _PatientPageState();
}

class _PatientPageState extends State<PatientPage> {
  late final Future<PatientHistory> _history = getIt<VisitHistoryRepository>()
      .patientHistory(widget.patientId)
      .then((r) => r.fold((f) => throw f, (h) => h));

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
                      lang.bi('visit_history'),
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
                  child: FutureBuilder<PatientHistory>(
                    future: _history,
                    builder: (context, snap) => switch (snap) {
                      AsyncSnapshot(hasError: true, :final error) => Text(
                        '$error',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      AsyncSnapshot(hasData: true, :final data) => _Profile(
                        history: data!,
                        lang: lang,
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

/// "Today", "Overdue · 28 Nov" or the date: how far off her next visit is.
String dueText(DateTime next, AppLanguage lang) {
  final due = DateUtils.dateOnly(next);
  final today = DateUtils.dateOnly(DateTime.now());
  if (due.isBefore(today)) return '${lang.tr('overdue')} · ${shortDate(due)}';
  if (due == today) return lang.tr('today');
  return shortDate(due);
}

class _Profile extends StatelessWidget {
  const _Profile({required this.history, required this.lang});
  final PatientHistory history;
  final AppLanguage lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final w = history.patient;
    final visits = history.visits; // newest first
    final latest = visits.firstOrNull?.summary;
    final sub = [
      if (w.age != null) '${w.age} ${lang.tr('years')}',
      if (w.currentMonth != null) '${lang.tr('month')} ${w.currentMonth}',
      if (w.village.isNotEmpty) w.village,
      '${lang.tr('checkups')} ${w.ancCheckups}',
    ].join(' · ');

    // Oldest -> newest, only visits that recorded the value.
    String trend(Iterable<String?> values) =>
        values.nonNulls.toList().reversed.join(' → ');
    final bpTrend = trend(visits.map((v) => v.bp));
    final hbTrend = trend(visits.map((v) => v.hb?.toString()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: theme.colorScheme.riskContainer(
                latest?.riskLevel ?? 'normal',
              ),
              foregroundColor: theme.colorScheme.onRiskContainer(
                latest?.riskLevel ?? 'normal',
              ),
              child: Text(
                w.name.characters.first.toUpperCase(),
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(w.name, style: theme.textTheme.headlineSmall),
                  Text(
                    sub,
                    style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Builder(
          builder: (context) {
            final idle = context.select<IntakeBloc, bool>(
              (b) =>
                  b.state.status != ConnectionStatus.connecting &&
                  b.state.status != ConnectionStatus.connected,
            );
            return Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: idle
                    ? () {
                        startVisitFor(context, w.id);
                        // Close every pop-up (her timeline, a visit opened before it): the visit
                        // opens on the start page.
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      }
                    : null,
                icon: const Icon(Icons.mic_rounded),
                label: Text(lang.tr('start')),
              ),
            );
          },
        ),
        if (latest != null) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              RiskPill(
                level: latest.riskLevel,
                label: lang.tr(latest.riskLevel),
              ),
              Text(
                '${lang.tr('next_due')}: ${dueText(latest.nextVisit, lang)}',
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
        ],
        if (visits.length > 1 &&
            (bpTrend.isNotEmpty || hbTrend.isNotEmpty)) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.tr('trend'),
                  style: theme.textTheme.labelMedium?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 4),
                if (bpTrend.isNotEmpty)
                  Text('BP  $bpTrend', style: theme.textTheme.bodyLarge),
                if (hbTrend.isNotEmpty)
                  Text('Hb  $hbTrend', style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (visits.isEmpty)
          Text(
            lang.tr('no_history'),
            style: theme.textTheme.bodyLarge?.copyWith(color: p.muted),
          )
        else
          for (final (i, v) in visits.indexed)
            _TimelineEntry(visit: v, lang: lang, last: i == visits.length - 1),
      ],
    );
  }
}

/// One visit on her timeline: a risk-coloured dot and line, the vitals, tap for the full visit.
class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.visit,
    required this.lang,
    required this.last,
  });
  final VisitDetail visit;
  final AppLanguage lang;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final s = visit.summary;
    final color = theme.colorScheme.riskColor(s.riskLevel);
    final vitals = [
      if (visit.bp != null) 'BP ${visit.bp}',
      if (visit.hb != null) 'Hb ${visit.hb}',
      if (visit.weightKg != null) '${visit.weightKg} kg',
      if (s.month != null) '${lang.tr('month')} ${s.month}',
    ].join(' · ');
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 18),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!last) Expanded(child: Container(width: 2, color: p.line)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () =>
                      showVisitDetail(context, s.id, showHistory: false),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${shortDate(s.date)} ${s.date.year}',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            RiskPill(
                              level: s.riskLevel,
                              label: lang.tr(s.riskLevel),
                            ),
                          ],
                        ),
                        if (vitals.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(vitals, style: theme.textTheme.bodyMedium),
                        ],
                        if (visit.dangerSigns.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${lang.tr('danger_signs')}: ${visit.dangerSigns.join(', ')}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${lang.tr('next_due')}: ${shortDate(s.nextVisit)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
