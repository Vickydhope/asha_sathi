/// A Saathi (ASHA) profile; each one has her own patient list.
class AshaProfile {
  const AshaProfile({
    required this.id,
    required this.name,
    required this.village,
  });
  final String id;
  final String name;
  final String village;
}

/// One saved visit, as listed under "Recent visits".
class VisitSummary {
  const VisitSummary({
    required this.id,
    required this.patientName,
    required this.village,
    required this.date,
    required this.riskLevel,
    required this.nextVisit,
    this.month,
    this.patientId = '',
  });

  final String id;
  final String patientName;
  final String village;
  final DateTime date;
  final String riskLevel; // normal | high | urgent
  final DateTime nextVisit;
  final int? month;
  final String patientId;
}

/// One woman on an ASHA's list, as of today.
class PatientInfo {
  const PatientInfo({
    required this.id,
    required this.name,
    required this.village,
    this.age,
    this.currentMonth,
    this.ancCheckups = 0,
  });
  final String id;
  final String name;
  final String village;
  final int? age;

  /// Estimated from the month recorded and the time since.
  final int? currentMonth;
  final int ancCheckups;
}

/// A woman and all her saved visits, newest first.
class PatientHistory {
  const PatientHistory({required this.patient, required this.visits});
  final PatientInfo patient;
  final List<VisitDetail> visits;
}

/// A saved visit with everything that was recorded.
class VisitDetail {
  const VisitDetail({
    required this.summary,
    required this.age,
    required this.checkups,
    required this.bp,
    required this.hb,
    required this.weightKg,
    required this.dangerSigns,
    required this.medicines,
    required this.deliveryPlace,
    required this.riskReasons,
    required this.riskAction,
    required this.records,
  });

  final VisitSummary summary;
  final int? age;
  final int? checkups;
  final String? bp; // "150/100"
  final double? hb;
  final double? weightKg;
  final List<String> dangerSigns; // labels in the visit's language
  final String medicines;
  final String? deliveryPlace;
  final List<String> riskReasons;
  final String riskAction;
  final List<String> records;
}
