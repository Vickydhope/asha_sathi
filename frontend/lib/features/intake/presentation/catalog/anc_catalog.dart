import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';
import 'package:json_schema_builder/json_schema_builder.dart'
    hide ValidationResult;

import '../../../../core/theme/app_theme.dart';

/// Must match `CATALOG_ID` in backend/a2ui.py.
const String ancCatalogId = 'https://intake.dev/catalogs/anc/v1/catalog.json';

/// Surface the agent keeps alive for the whole visit (docked beside the step).
const String panelSurfaceId = 'visit_panel';

/// One v1.0 catalog: every basic component (Text, TextField, CheckBox,
/// DateTimeInput, ChoicePicker, Button, Row, Column, Card, ...) plus the ANC widgets.
CatalogImplementation ancCatalog() {
  final CatalogImplementation basic = basicCatalog();
  return CatalogImplementation(
    id: ancCatalogId,
    title: 'ANC home visit',
    description: 'A2UI basic catalog plus ANC home-visit widgets.',
    protocolVersion: A2uiProtocolVersion.v1_0,
    components: [
      for (final c in BasicComponents.all)
        if (c.name != 'Card') c,
      roomyCard,
      pregnancyMonthPicker,
      symptomChipGroup,
      sayHint,
      patientPicker,
      countdownButton,
      ancRecordPanel,
      visitSummaryCard,
    ],
    functions: basic.functions.values.toList(),
    definitions: BasicComponents.api.definitions,
    instructions: basic.instructions,
  );
}

/// The basic `Card` (same schema), with more padding than the basic
/// renderer's 8 px so step cards breathe.
final ComponentImplementation roomyCard = ComponentImplementation(
  name: 'Card',
  schema: BasicComponents.card.schema,
  allowedParents: BasicComponents.card.allowedParents,
  allowedChildren: BasicComponents.card.allowedChildren,
  builder: (context, node, props, buildChild) {
    final child = props.child('child');
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: child == null ? null : buildChild(child),
      ),
    );
  },
);

final Schema _action = Schema.fromMap({
  r'$ref': r'common_types.json#/$defs/Action',
});

/// Writes [value] to [binding], reporting a rejected write on the surface.
void _write(
  BuildContext context,
  WritableBinding<Object?> binding,
  Object? value,
) {
  try {
    binding.set(value);
  } on A2uiDataError catch (e) {
    final surface = A2uiSurface.of(context);
    unawaited(
      surface.dispatchError(
        A2uiRendererError(
          code: e.code,
          surfaceId: surface.id,
          message: e.message,
          path: e.path,
        ),
      ),
    );
  }
}

String? _nonEmpty(String? s) => (s == null || s.trim().isEmpty) ? null : s;

/// Words around the data, sent by the agent in the visit language as the
/// `labels` prop (backend/i18n.py). English fallbacks keep a widget usable
/// if a label is missing.
extension type const Labels(Map<Object?, Object?> _m) {
  static Labels of(ComponentProps props) =>
      Labels((props.value('labels') as Map?) ?? const {});

  String call(String key, String fallback) => switch (_m[key]) {
    final String v when v.isNotEmpty => v,
    _ => fallback,
  };
}

final Schema _labels = Schema.object(
  description: 'Display words in the visit language (key -> text).',
);

// ---------------------------------------------------------------------------
// SayHint: "what to say now" bubble, so the step explains itself
// ---------------------------------------------------------------------------

final ComponentImplementation sayHint = ComponentImplementation(
  name: 'SayHint',
  schema: Schema.object(
    description: 'An example of what the ASHA can say for this step.',
    properties: {'text': CommonSchemasV1.dynamicString},
    required: ['text'],
  ),
  builder: (context, node, props, buildChild) =>
      SayHintBubble(text: props.string('text') ?? ''),
);

class SayHintBubble extends StatelessWidget {
  const SayHintBubble({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
          bottomRight: Radius.circular(16),
          bottomLeft: Radius.circular(4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.record_voice_over_rounded, size: 20, color: p.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PatientPicker: the ASHA's own list; tap a woman, search, or add a new one
// ---------------------------------------------------------------------------

final ComponentImplementation patientPicker = ComponentImplementation(
  name: 'PatientPicker',
  schema: Schema.object(
    description:
        'The ASHA\'s patient list. patients: [{id, name, subtitle, risk, lastVisit}]. A tap writes the id to '
        'value, then runs action; newAction adds a new patient.',
    properties: {
      'patients': Schema.list(),
      'value': CommonSchemasV1.dynamicString,
      'action': _action,
      'newAction': _action,
      'labels': _labels,
    },
    required: ['patients', 'value', 'action'],
  ),
  builder: (context, node, props, buildChild) {
    final binding = props.writable('value');
    final select = props.action('action');
    final add = props.action('newAction');
    final patients = [
      for (final p in props.list('patients'))
        if (p is Map && p['id'] is String) p,
    ];
    return _PatientPicker(
      patients: patients,
      labels: Labels.of(props),
      onSelect: binding == null || select == null
          ? null
          : (id) {
              _write(
                context,
                binding,
                id,
              ); // the action's context reads this path
              unawaited(select());
            },
      onAdd: add == null ? null : () => unawaited(add()),
    );
  },
);

class _PatientPicker extends StatefulWidget {
  const _PatientPicker({
    required this.patients,
    required this.labels,
    this.onSelect,
    this.onAdd,
  });

  final List<Map<Object?, Object?>> patients;
  final Labels labels;
  final ValueChanged<String>? onSelect;
  final VoidCallback? onAdd;

  @override
  State<_PatientPicker> createState() => _PatientPickerState();
}

class _PatientPickerState extends State<_PatientPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final l = widget.labels;
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final x in widget.patients)
        if (q.isEmpty ||
            '${x['name']}'.toLowerCase().contains(q) ||
            '${x['subtitle']}'.toLowerCase().contains(q))
          x,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.patients.length > 4) ...[
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: l('search', 'Search by name'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l('no_patients', 'No one found'),
              style: TextStyle(color: p.muted),
            ),
          ),
        for (final x in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: p.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: widget.onSelect == null
                    ? null
                    : () => widget.onSelect!(x['id']! as String),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: theme.colorScheme.primaryContainer,
                        foregroundColor: theme.colorScheme.onPrimaryContainer,
                        child: Text(
                          '${x['name']}'.characters.first.toUpperCase(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${x['name']}',
                              style: theme.textTheme.titleMedium,
                            ),
                            if ('${x['subtitle'] ?? ''}'.isNotEmpty)
                              Text(
                                '${x['subtitle']}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: p.muted,
                                ),
                              ),
                            if ('${x['lastVisit'] ?? ''}'.isNotEmpty)
                              Text(
                                '${x['lastVisit']}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: p.accent,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (x['risk'] case final String risk when risk.isNotEmpty)
                        RiskPill(
                          level: risk,
                          label: _riskTitle(risk, l).split(' · ').last,
                        ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, color: p.muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: Text(l('add_patient', 'Add new patient')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// CountdownButton: a button that shows the seconds left before the visit closes itself
// ---------------------------------------------------------------------------

final ComponentImplementation countdownButton = ComponentImplementation(
  name: 'CountdownButton',
  schema: Schema.object(
    description: 'Button with a live countdown (seconds) until the agent closes the visit by itself.',
    properties: {
      'label': CommonSchemasV1.dynamicString,
      'seconds': CommonSchemasV1.dynamicNumber,
      'action': _action,
      'weight': Schema.number(),
    },
    required: ['label', 'seconds', 'action'],
  ),
  builder: (context, node, props, buildChild) {
    final action = props.action('action');
    return CountdownButton(
      label: props.string('label') ?? '',
      seconds: (props.number('seconds') ?? 30).round(),
      onPressed: action == null ? null : () => unawaited(action()),
    );
  },
);

class CountdownButton extends StatefulWidget {
  const CountdownButton({
    super.key,
    required this.label,
    required this.seconds,
    this.onPressed,
  });
  final String label;
  final int seconds;
  final VoidCallback? onPressed;

  @override
  State<CountdownButton> createState() => _CountdownButtonState();
}

class _CountdownButtonState extends State<CountdownButton> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 0) {
        t.cancel();
        return;
      }
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return OutlinedButton(
      onPressed: widget.onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Semantics(
            label: '${_left}s',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_outlined, size: 14, color: p.muted),
                  const SizedBox(width: 4),
                  Text(
                    '${_left}s',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: p.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PregnancyMonthPicker: 1-9 months grouped by trimester
// ---------------------------------------------------------------------------

final ComponentImplementation pregnancyMonthPicker = ComponentImplementation(
  name: 'PregnancyMonthPicker',
  schema: Schema.object(
    description: 'Pick the running pregnancy month (1-9). Bind value to a number path; 0 = not set.',
    properties: {
      'label': CommonSchemasV1.dynamicString,
      'value': CommonSchemasV1.dynamicNumber,
      'labels': _labels,
    },
    required: ['value'],
  ),
  builder: (context, node, props, buildChild) {
    final binding = props.writable('value');
    return MonthPicker(
      label: props.string('label') ?? 'Pregnancy month',
      labels: Labels.of(props),
      month: (props.number('value') ?? 0).round().clamp(0, 9),
      onChanged: binding == null ? null : (m) => _write(context, binding, m),
    );
  },
);

class MonthPicker extends StatelessWidget {
  const MonthPicker({
    super.key,
    required this.label,
    required this.month,
    this.labels = const Labels({}),
    this.onChanged,
  });

  final String label;
  final Labels labels;
  final int month;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) {
            // 9 equal buttons on wide cards, 3 rows of 3 (one per trimester) on phones.
            final perRow = c.maxWidth >= 420 ? 9 : 3;
            final size = ((c.maxWidth - (perRow - 1) * 8) / perRow).clamp(
              36.0,
              64.0,
            );
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var m = 1; m <= 9; m++)
                  _MonthButton(
                    month: m,
                    size: size,
                    selected: m == month,
                    passed: m < month,
                    onTap: onChanged == null ? null : () => onChanged!(m),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            month == 0
                ? labels('say_or_tap', 'Say it or tap')
                : '${labels('month', 'Month')} $month · '
                      '${labels('trimester_${(month - 1) ~/ 3 + 1}', '${const ['1st', '2nd', '3rd'][(month - 1) ~/ 3]} trimester')}',
            key: ValueKey(month),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.month,
    required this.size,
    required this.selected,
    required this.passed,
    this.onTap,
  });

  final int month;
  final double size;
  final bool selected;
  final bool passed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = selected
        ? scheme.primary
        : passed
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest.withValues(alpha: 0.5);
    final fg = selected
        ? scheme.onPrimary
        : passed
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Month $month',
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: size,
            height: size,
            alignment: Alignment.center,
            child: Text(
              '$month',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: fg,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SymptomChipGroup: multi-select filter chips ({label, value} or plain strings)
// ---------------------------------------------------------------------------

final ComponentImplementation symptomChipGroup = ComponentImplementation(
  name: 'SymptomChipGroup',
  schema: Schema.object(
    description: 'Multi-select chips. options: [{label, value}] or strings. Bind value to a string-list path.',
    properties: {
      'label': CommonSchemasV1.dynamicString,
      'options': Schema.list(),
      'value': CommonSchemasV1.dynamicStringList,
    },
    required: ['options', 'value'],
  ),
  builder: (context, node, props, buildChild) {
    final binding = props.writable('value');
    final selected = props.list('value').whereType<String>().toList();
    final options = <(String, String)>[
      for (final o in props.list('options'))
        if (o is Map && o['value'] is String)
          (
            o['value'] as String,
            ComponentProps.asString(o['label']) ?? o['value'] as String,
          )
        else if (o is String)
          (o, o),
    ];
    // Values extracted by voice that are not preset options still show up.
    final all = [
      ...options,
      for (final s in selected)
        if (!options.any((o) => o.$1 == s)) (s, s),
    ];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_nonEmpty(props.string('label')) case final String label)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(label, style: theme.textTheme.titleSmall),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label) in all)
              FilterChip(
                label: Text(label),
                selected: selected.contains(value),
                showCheckmark: false,
                avatar: selected.contains(value)
                    ? Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: scheme.onErrorContainer,
                      )
                    : null,
                selectedColor: scheme.errorContainer,
                labelStyle: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.35,
                  color: selected.contains(value)
                      ? scheme.onErrorContainer
                      : null,
                ),
                onSelected: binding == null
                    ? null
                    : (on) => _write(context, binding, [
                        for (final (v, _) in all)
                          if (v == value ? on : selected.contains(v)) v,
                      ]),
              ),
          ],
        ),
      ],
    );
  },
);

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------

String _riskTitle(String level, Labels l) => switch (level) {
  'urgent' => l('risk_urgent', 'Urgent'),
  'high' => l('risk_high', 'High risk'),
  _ => l('risk_normal', 'Normal'),
};

IconData _riskIcon(String level) => switch (level) {
  'urgent' => Icons.emergency_rounded,
  'high' => Icons.warning_amber_rounded,
  _ => Icons.verified_rounded,
};

/// Risk level, reasons and action, coloured by level.
class RiskBanner extends StatelessWidget {
  const RiskBanner({
    super.key,
    required this.risk,
    this.labels = const Labels({}),
    this.compact = false,
  });

  final Map<Object?, Object?> risk;
  final Labels labels;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final level = risk['level'] as String? ?? 'normal';
    final reasons =
        (risk['reasons'] as List?)?.whereType<String>().toList() ?? const [];
    final action = risk['action'] as String? ?? '';
    final fg = scheme.onRiskContainer(level);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: scheme.riskContainer(level),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(_riskIcon(level), color: scheme.riskColor(level)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _riskTitle(level, labels),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (!compact) ...[
              for (final r in reasons)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 32),
                  child: Text(
                    '• $r',
                    style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                  ),
                ),
              if (action.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 32),
                  child: Text(
                    action,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VitalTile extends StatelessWidget {
  const _VitalTile({
    required this.label,
    required this.value,
    this.unit = '',
    this.alert = false,
    this.dense = false,
  });

  final String label;
  final String? value;
  final String unit;
  final bool alert;

  /// Smaller value text for summaries such as "IFA ✓ · Calcium ✓ · Td 2".
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final has = value != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: alert
            ? scheme.errorContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              text: value ?? '—',
              style:
                  (dense
                          ? theme.textTheme.titleSmall
                          : theme.textTheme.titleLarge)
                      ?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: alert
                            ? scheme.onErrorContainer
                            : (has ? null : scheme.outline),
                      ),
              children: [
                if (has && unit.isNotEmpty)
                  TextSpan(text: ' $unit', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// AncRecordPanel: the live visit record (docked on wide screens, collapsible on phones)
// ---------------------------------------------------------------------------

final ComponentImplementation ancRecordPanel = ComponentImplementation(
  name: 'AncRecordPanel',
  schema: Schema.object(
    description: 'Live ANC visit record: mother, vitals, danger signs, risk, progress, next visit.',
    properties: {
      for (final k in [
        'womanName',
        'age',
        'checkups',
        'bpSystolic',
        'bpDiastolic',
        'hb',
        'weight',
        'medicines',
        'deliveryPlace',
        'nextVisit',
        'lastVisit',
      ])
        k: CommonSchemasV1.dynamicString,
      'month': CommonSchemasV1.dynamicNumber,
      'dangerSigns': CommonSchemasV1.dynamicStringList,
      'dangerAsked': CommonSchemasV1.dynamicBoolean,
      'risk': CommonSchemasV1.dynamicValue,
      'progress': CommonSchemasV1.dynamicValue,
      'labels': _labels,
    },
  ),
  builder: (context, node, props, buildChild) => _RecordPanel(props: props),
);

class _RecordPanel extends StatefulWidget {
  const _RecordPanel({required this.props});
  final ComponentProps props;

  @override
  State<_RecordPanel> createState() => _RecordPanelState();
}

class _RecordPanelState extends State<_RecordPanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    final l = Labels.of(p);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Docked beside the form on wide screens: always open. Phones: collapsible.
    final docked = MediaQuery.sizeOf(context).width >= 900;
    final open = docked || _expanded;

    final name = _nonEmpty(p.string('womanName'));
    final month = (p.number('month') ?? 0).round();
    final age = _nonEmpty(p.string('age'));
    final checkups = _nonEmpty(p.string('checkups'));
    final sys = _nonEmpty(p.string('bpSystolic'));
    final dia = _nonEmpty(p.string('bpDiastolic'));
    final hb = _nonEmpty(p.string('hb'));
    final risk = (p.value('risk') as Map?) ?? const {};
    final level = risk['level'] as String? ?? 'normal';
    final progress =
        (p.value('progress') as List?)?.whereType<Map>().toList() ?? const [];
    final signs = p.list('dangerSigns').whereType<String>().toList();
    final bpHigh =
        (int.tryParse(sys ?? '') ?? 0) >= 140 ||
        (int.tryParse(dia ?? '') ?? 0) >= 90;
    final hbLow = (double.tryParse(hb ?? '') ?? 99) < 11;

    final subtitle = [
      if (age != null) '$age ${l('years', 'yrs')}',
      if (month > 0) '${l('month', 'Month')} $month',
      if (checkups != null) 'ANC $checkups',
    ].join(' · ');

    final header = InkWell(
      onTap: docked ? null : () => setState(() => _expanded = !_expanded),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: scheme.riskContainer(level),
              foregroundColor: scheme.onRiskContainer(level),
              child: Text(
                name?.characters.first.toUpperCase() ?? '?',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name ?? l('new_visit', 'New ANC visit'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (_nonEmpty(p.string('lastVisit')) case final String last)
                    Text(
                      last,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.secondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (!open) ...[
              RiskPill(
                level: level,
                label: _riskTitle(level, l).split(' · ').last,
              ),
              const SizedBox(width: 4),
            ],
            if (!docked) Icon(open ? Icons.expand_less : Icons.expand_more),
          ],
        ),
      ),
    );

    return Card(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            if (month > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: month / 9),
                    duration: const Duration(milliseconds: 500),
                    builder: (_, v, _) =>
                        LinearProgressIndicator(value: v, minHeight: 6),
                  ),
                ),
              ),
            if (open)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RiskBanner(risk: risk, labels: l),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, c) {
                        final w = (c.maxWidth - 8) / 2;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            SizedBox(
                              width: w,
                              child: _VitalTile(
                                label: 'BP',
                                value: sys == null && dia == null
                                    ? null
                                    : '${sys ?? '?'}/${dia ?? '?'}',
                                alert: bpHigh,
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: _VitalTile(
                                label: 'Hb',
                                value: hb,
                                unit: 'g/dL',
                                alert: hbLow,
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: _VitalTile(
                                label: l('weight', 'Weight'),
                                value: _nonEmpty(p.string('weight')),
                                unit: 'kg',
                              ),
                            ),
                            SizedBox(
                              width: w,
                              child: _VitalTile(
                                label: l('meds', 'Meds'),
                                value: _nonEmpty(p.string('medicines')),
                                dense: true,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l('step_danger_signs', 'Danger signs'),
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    if (signs.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final s in signs)
                            Chip(
                              label: Text(s),
                              backgroundColor: scheme.errorContainer,
                              labelStyle: TextStyle(
                                color: scheme.onErrorContainer,
                              ),
                              side: BorderSide.none,
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      )
                    else
                      Text(
                        (p.boolean('dangerAsked') ?? false)
                            ? l('none', 'None')
                            : l('not_asked', 'Not asked yet'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    if (_nonEmpty(p.string('deliveryPlace'))
                        case final String place) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.local_hospital_outlined,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text('${l('delivery', 'Delivery')}: $place'),
                          ),
                        ],
                      ),
                    ],
                    const Divider(height: 28),
                    for (final step in progress)
                      _ProgressRow(
                        step: step,
                        notApplicable: l('not_applicable', 'not applicable'),
                      ),
                    if (_nonEmpty(p.string('nextVisit'))
                        case final String next) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            size: 18,
                            color: scheme.riskColor(level),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${l('next_visit', 'Next visit')}: $next',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class RiskPill extends StatelessWidget {
  const RiskPill({super.key, required this.level, required this.label});
  final String level;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.riskContainer(level),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_riskIcon(level), size: 16, color: scheme.riskColor(level)),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: scheme.onRiskContainer(level)),
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.step, required this.notApplicable});
  final Map<Object?, Object?> step;
  final String notApplicable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = step['status'] as String? ?? 'todo';
    final (IconData icon, Color color) = switch (status) {
      'done' => (Icons.check_circle_rounded, scheme.primary),
      'current' => (Icons.radio_button_checked_rounded, scheme.secondary),
      'skipped' => (Icons.remove_circle_outline_rounded, scheme.outlineVariant),
      _ => (Icons.circle_outlined, scheme.outline),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${step['title'] ?? ''}${status == 'skipped' ? '  ($notApplicable)' : ''}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: status == 'current' ? FontWeight.w700 : null,
                color: status == 'skipped' ? scheme.outline : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// VisitSummaryCard: review, generated paperwork, Confirm & save
// ---------------------------------------------------------------------------

final ComponentImplementation visitSummaryCard = ComponentImplementation(
  name: 'VisitSummaryCard',
  schema: Schema.object(
    description: 'End-of-visit review with risk, next visit, generated records and a confirm action.',
    properties: {
      'womanName': CommonSchemasV1.dynamicString,
      'month': CommonSchemasV1.dynamicNumber,
      'risk': CommonSchemasV1.dynamicValue,
      'nextVisit': CommonSchemasV1.dynamicString,
      'records': CommonSchemasV1.dynamicStringList,
      'confirmed': CommonSchemasV1.dynamicBoolean,
      'savedNote': CommonSchemasV1.dynamicString,
      'nextVisitDate': CommonSchemasV1.dynamicString,
      'suggestedNextVisit': CommonSchemasV1.dynamicString,
      'dateAction': _action,
      'action': _action,
      'labels': _labels,
    },
    required: ['action'],
  ),
  builder: (context, node, props, buildChild) {
    final l = Labels.of(props);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final confirmed = props.boolean('confirmed') ?? false;
    final risk = (props.value('risk') as Map?) ?? const {};
    final records = props.list('records').whereType<String>().toList();
    final month = (props.number('month') ?? 0).round();
    final action = props.action('action');
    final chosen = DateTime.tryParse(props.string('nextVisitDate') ?? '');
    final suggested = DateTime.tryParse(
      props.string('suggestedNextVisit') ?? '',
    );
    final dateBinding = props.writable('nextVisitDate');
    final dateAction = props.action('dateAction');
    // She decides the date: write it, then tell the agent right away.
    void setDate(DateTime d) {
      if (dateBinding == null) return;
      _write(context, dateBinding, _isoDate(d));
      if (dateAction != null) unawaited(dateAction());
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l('summary_title', 'Visit summary'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${props.string('womanName') ?? ''}${month > 0 ? ' · ${l('month', 'Month')} $month' : ''}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            RiskBanner(risk: risk, labels: l),
            const SizedBox(height: 12),
            _NextVisitPicker(
              chosen: chosen,
              suggested: suggested,
              labels: l,
              enabled: !confirmed && dateBinding != null,
              onChanged: setDate,
            ),
            const SizedBox(height: 4),
            Text(
              l('paperwork', 'Paperwork generated'),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            for (final r in records)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.task_alt_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(r)),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            if (_nonEmpty(props.string('savedNote'))
                case final String note) ...[
              Row(
                children: [
                  Icon(
                    Icons.cloud_done_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(note, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (!confirmed && chosen == null) ...[
              Text(
                l(
                  'date_needed',
                  'Choose the next visit date before confirming',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.error,
                ),
              ),
              const SizedBox(height: 10),
            ] else if (!confirmed) ...[
              SayHintBubble(
                text: l(
                  'confirm_hint',
                  "Check the details, then say “yes, that's right” or tap Confirm below",
                ),
              ),
              const SizedBox(height: 12),
            ],
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.center,
                children: [...previous, ?current],
              ),
              // Full width: the one action on this card.
              child: confirmed
                  ? FilledButton.tonalIcon(
                      key: const ValueKey('saved'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      onPressed: null,
                      icon: const Icon(Icons.check_circle_rounded),
                      label: Text(l('saved', 'Saved')),
                    )
                  : FilledButton.icon(
                      key: const ValueKey('confirm'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      // Disabled until she has chosen the next visit date.
                      onPressed: action == null || chosen == null
                          ? null
                          : () => unawaited(action()),
                      icon: const Icon(Icons.done_all_rounded),
                      label: Text(l('confirm', 'Confirm & save')),
                    ),
            ),
          ],
        ),
      ),
    );
  },
);

const _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
String _fmtDate(DateTime d) => '${d.day} ${_monthNames[d.month - 1]} ${d.year}';
String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Next visit date: the ASHA's choice. Shows the rules' suggestion as a one-tap option and a
/// date picker; editable until the visit is confirmed.
class _NextVisitPicker extends StatelessWidget {
  const _NextVisitPicker({
    required this.chosen,
    required this.suggested,
    required this.labels,
    required this.enabled,
    required this.onChanged,
  });

  final DateTime? chosen;
  final DateTime? suggested;
  final Labels labels;
  final bool enabled;
  final ValueChanged<DateTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: chosen ?? suggested ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 300)),
      helpText: labels('next_visit_date', 'Next visit date'),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final l = labels;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: chosen == null && enabled ? theme.colorScheme.error : p.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_rounded, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l('next_visit_date', 'Next visit date'),
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            chosen == null
                ? l('not_chosen', 'Not chosen yet')
                : _fmtDate(chosen!),
            style: theme.textTheme.titleLarge?.copyWith(
              color: chosen == null ? p.muted : null,
            ),
          ),
          if (suggested != null) ...[
            const SizedBox(height: 4),
            Text(
              '${l('suggested', 'Suggested')}: ${_fmtDate(suggested!)}',
              style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
            ),
          ],
          if (enabled) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (suggested != null && chosen != suggested)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: () => onChanged(suggested!),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(l('use_suggested', 'Use this date')),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () => _pick(context),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: Text(l('pick_date', 'Pick a date')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
