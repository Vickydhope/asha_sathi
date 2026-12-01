import 'package:flutter_test/flutter_test.dart';
import 'package:intake_app/features/intake/data/visit_history_repository_impl.dart';
import 'package:intake_app/features/intake/domain/entities/intake_session.dart';
import 'package:intake_app/features/intake/presentation/pages/patient_page.dart';

void main() {
  test('her history parses from GET /api/patients/{id}, newest visit first', () {
    Map<String, dynamic> visit(String id, String risk, int sys, String next) => {
      'id': id,
      'patient_id': 'p-1',
      'patient_name': 'Sunita Devi',
      'village': 'Rampur',
      'created_at': '2026-11-28T10:00:00+00:00',
      'risk_level': risk,
      'next_visit': next,
      'record': {
        'state': {'pregnancy_month': 8, 'bp_systolic': sys, 'bp_diastolic': 100, 'hb': 9.5},
        'risk': {'level': risk, 'reasons': <String>[]},
        'records': <String>[],
      },
    };
    final h = PatientHistoryModel({
      'patient': {
        'id': 'p-1',
        'name': 'Sunita Devi',
        'village': 'Rampur',
        'age': 24,
        'current_month': 8,
        'anc_checkups': 3,
      },
      'visits': [visit('v-2', 'urgent', 150, '2026-12-01'), visit('v-1', 'high', 140, '2026-12-05')],
    }).toEntity();
    expect(h.patient.name, 'Sunita Devi');
    expect(h.patient.currentMonth, 8);
    expect(h.patient.ancCheckups, 3);
    expect(h.visits.map((v) => v.summary.id), ['v-2', 'v-1']);
    expect(h.visits.first.bp, '150/100');
    expect(h.visits.first.summary.patientId, 'p-1');
  });

  test('due text: overdue, today, or the date', () {
    final today = DateTime.now();
    const en = AppLanguage.en;
    expect(dueText(today.subtract(const Duration(days: 2)), en), startsWith('Overdue · '));
    expect(dueText(today, en), 'Today');
    expect(dueText(today.add(const Duration(days: 3)), en), isNot(anyOf('Today', startsWith('Overdue'))));
  });
}
