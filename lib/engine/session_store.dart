import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'finger_parser.dart';
import 'payroll_engine.dart';

class ExportHistoryEntry {
  final String empName;
  final String empId;
  final String productType;
  final String fileName;
  final DateTime exportedAt;

  const ExportHistoryEntry({
    required this.empName,
    required this.empId,
    required this.productType,
    required this.fileName,
    required this.exportedAt,
  });

  Map<String, dynamic> toJson() => {
        'empName': empName,
        'empId': empId,
        'productType': productType,
        'fileName': fileName,
        'exportedAt': exportedAt.toIso8601String(),
      };

  static ExportHistoryEntry fromJson(Map<String, dynamic> j) {
    return ExportHistoryEntry(
      empName: (j['empName'] ?? '').toString(),
      empId: (j['empId'] ?? '').toString(),
      productType: (j['productType'] ?? '').toString(),
      fileName: (j['fileName'] ?? '').toString(),
      exportedAt: DateTime.tryParse((j['exportedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class SessionStore extends ChangeNotifier {
  SessionStore._();
  static final SessionStore instance = SessionStore._();

  static const _kSessionKey = 'syam_session_result_v1';
  static const _kHistoryKey = 'syam_export_history_v1';

  FingerImportResult? _activeResult;
  DateTime? _lastSavedAt;
  List<ExportHistoryEntry> _exportHistory = [];
  bool _initialized = false;

  FingerImportResult? get activeResult => _activeResult;
  DateTime? get lastSavedAt => _lastSavedAt;
  List<ExportHistoryEntry> get exportHistory =>
      List.unmodifiable(_exportHistory);

  Future<void> init() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final rawSession = prefs.getString(_kSessionKey);
    if (rawSession != null && rawSession.isNotEmpty) {
      try {
        final map = jsonDecode(rawSession) as Map<String, dynamic>;
        _lastSavedAt = DateTime.tryParse((map['savedAt'] ?? '').toString());
        if (map['result'] is Map<String, dynamic>) {
          _activeResult =
              _resultFromJson(map['result'] as Map<String, dynamic>);
        }
      } catch (_) {
        _activeResult = null;
      }
    }
    final rawHist = prefs.getString(_kHistoryKey);
    if (rawHist != null && rawHist.isNotEmpty) {
      try {
        final list = jsonDecode(rawHist) as List<dynamic>;
        _exportHistory = list
            .whereType<Map<String, dynamic>>()
            .map(ExportHistoryEntry.fromJson)
            .toList();
      } catch (_) {
        _exportHistory = [];
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> saveActiveResult(FingerImportResult? result) async {
    _activeResult = result;
    _lastSavedAt = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    if (result == null) {
      await prefs.remove(_kSessionKey);
    } else {
      final payload = {
        'savedAt': _lastSavedAt!.toIso8601String(),
        'result': _resultToJson(result),
      };
      await prefs.setString(_kSessionKey, jsonEncode(payload));
    }
    notifyListeners();
  }

  Future<void> saveCurrent() async {
    if (_activeResult == null) return;
    await saveActiveResult(_activeResult);
  }

  Future<void> recordExport({
    required String empName,
    required String empId,
    required String productType,
    required String fileName,
  }) async {
    final entry = ExportHistoryEntry(
      empName: empName,
      empId: empId,
      productType: productType,
      fileName: fileName,
      exportedAt: DateTime.now(),
    );
    _exportHistory = [entry, ..._exportHistory].take(40).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHistoryKey,
      jsonEncode(_exportHistory.map((e) => e.toJson()).toList()),
    );
    await saveCurrent();
  }

  Future<void> clearExportHistory() async {
    _exportHistory = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kHistoryKey);
    notifyListeners();
  }

  static Map<String, dynamic> _resultToJson(FingerImportResult r) => {
        'fileName': r.fileName,
        'reportTitle': r.reportTitle,
        'periodStart': r.periodStart?.toIso8601String(),
        'periodEnd': r.periodEnd?.toIso8601String(),
        'packages': r.packages.map(_pkgToJson).toList(),
      };

  static FingerImportResult _resultFromJson(Map<String, dynamic> j) {
    final pkgs = (j['packages'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_pkgFromJson)
        .toList();
    return FingerImportResult(
      fileName: (j['fileName'] ?? '').toString(),
      reportTitle: (j['reportTitle'] ?? '').toString(),
      periodStart: j['periodStart'] != null
          ? DateTime.tryParse(j['periodStart'].toString())
          : null,
      periodEnd: j['periodEnd'] != null
          ? DateTime.tryParse(j['periodEnd'].toString())
          : null,
      packages: pkgs,
    );
  }

  static Map<String, dynamic> _pkgToJson(EmployeePackage p) => {
        'userId': p.userId,
        'fullName': p.fullName,
        'department': p.department,
        'autoDetectedRoster': p.autoDetectedRoster.name,
        'rosterType': p.rosterType.name,
        'weeklyOffDays': p.weeklyOffDays.toList(),
        'days': p.days.map(_dayToJson).toList(),
        'basicSalary': p.basicSalary,
        'maritalStatus': p.maritalStatus,
        'bpjsKesExtraDeps': p.bpjsKesExtraDeps,
        'position': p.position,
        'level': p.level,
        'location': p.location,
        'npwp': p.npwp,
        'bankName': p.bankName,
        'bankAccount': p.bankAccount,
        'contractNo': p.contractNo,
        'prorataDeduction': p.prorataDeduction,
        'pph21Override': p.pph21Override,
        'extras': p.extras.map(_extraToJson).toList(),
      };

  static EmployeePackage _pkgFromJson(Map<String, dynamic> j) {
    final pkg = EmployeePackage(
      userId: (j['userId'] ?? '').toString(),
      fullName: (j['fullName'] ?? '').toString(),
      department: (j['department'] ?? '').toString(),
      autoDetectedRoster: _rosterFromName(j['autoDetectedRoster']?.toString()),
      rosterType: _rosterFromName(j['rosterType']?.toString()),
      weeklyOffDays: (j['weeklyOffDays'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toSet(),
      days: (j['days'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_dayFromJson)
          .toList(),
      basicSalary: (j['basicSalary'] as num?)?.toInt() ?? 3843100,
      maritalStatus: (j['maritalStatus'] ?? 'M0').toString(),
      bpjsKesExtraDeps: (j['bpjsKesExtraDeps'] as num?)?.toInt() ?? 0,
      position: (j['position'] ?? '').toString(),
      level: (j['level'] ?? 'Non Staff').toString(),
      location: (j['location'] ?? 'Kintap').toString(),
      npwp: (j['npwp'] ?? '0,00').toString(),
      bankName: (j['bankName'] ?? 'BNI').toString(),
      bankAccount: (j['bankAccount'] ?? '').toString(),
      contractNo: (j['contractNo'] ?? '').toString(),
      prorataDeduction: (j['prorataDeduction'] as num?)?.toInt() ?? 0,
      extras: (j['extras'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_extraFromJson)
          .toList(),
    );
    if (j['pph21Override'] != null) {
      pkg.pph21Override = (j['pph21Override'] as num).toInt();
    }
    return pkg;
  }

  static Map<String, dynamic> _dayToJson(DayRecord d) => {
        'date': d.date.toIso8601String(),
        'rawIn': d.rawIn,
        'rawOut': d.rawOut,
        'devIn': d.devIn,
        'devOut': d.devOut,
        'isFailedFinger': d.isFailedFinger,
        'isNationalHoliday': d.isNationalHoliday,
        'status': d.status.name,
        'dayInBlock': d.dayInBlock,
        'extraHours': d.extraHours,
        'editedIn': d.editedIn,
        'editedOut': d.editedOut,
        'note': d.note,
        'isManuallyEdited': d.isManuallyEdited,
        'ot': {
          'workHours': d.ot.workHours,
          'normalHours': d.ot.normalHours,
          'otHours': d.ot.otHours,
          'x15': d.ot.x15,
          'x2': d.ot.x2,
          'x3': d.ot.x3,
          'x4': d.ot.x4,
          'otUnits': d.ot.otUnits,
        },
      };

  static DayRecord _dayFromJson(Map<String, dynamic> j) {
    final otMap = j['ot'] as Map<String, dynamic>? ?? const {};
    return DayRecord(
      date: DateTime.tryParse((j['date'] ?? '').toString()) ?? DateTime.now(),
      rawIn: j['rawIn']?.toString(),
      rawOut: j['rawOut']?.toString(),
      devIn: j['devIn']?.toString(),
      devOut: j['devOut']?.toString(),
      isFailedFinger: j['isFailedFinger'] == true,
      isNationalHoliday: j['isNationalHoliday'] == true,
      status: _statusFromName(j['status']?.toString()),
      dayInBlock: (j['dayInBlock'] as num?)?.toInt() ?? 0,
      extraHours: (j['extraHours'] as num?)?.toDouble() ?? 0.0,
      editedIn: j['editedIn']?.toString(),
      editedOut: j['editedOut']?.toString(),
      note: (j['note'] ?? '').toString(),
      isManuallyEdited: j['isManuallyEdited'] == true,
      ot: DayOtBreakdown(
        workHours: (otMap['workHours'] as num?)?.toDouble() ?? 0,
        normalHours: (otMap['normalHours'] as num?)?.toDouble() ?? 0,
        otHours: (otMap['otHours'] as num?)?.toDouble() ?? 0,
        x15: (otMap['x15'] as num?)?.toDouble() ?? 0,
        x2: (otMap['x2'] as num?)?.toDouble() ?? 0,
        x3: (otMap['x3'] as num?)?.toDouble() ?? 0,
        x4: (otMap['x4'] as num?)?.toDouble() ?? 0,
        otUnits: (otMap['otUnits'] as num?)?.toDouble() ?? 0,
      ),
    );
  }

  static Map<String, dynamic> _extraToJson(SlipExtraItem e) => {
        'id': e.id,
        'category': e.category.name,
        'label': e.label,
        'amount': e.amount,
        'percentOfBasic': e.percentOfBasic,
      };

  static SlipExtraItem _extraFromJson(Map<String, dynamic> j) => SlipExtraItem(
        id: (j['id'] ?? '').toString(),
        category: _catFromName(j['category']?.toString()),
        label: (j['label'] ?? '').toString(),
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        percentOfBasic: (j['percentOfBasic'] as num?)?.toDouble() ?? 0.0,
      );

  static RosterType _rosterFromName(String? name) {
    for (final v in RosterType.values) {
      if (v.name == name) return v;
    }
    return RosterType.roster52;
  }

  static DayStatus _statusFromName(String? name) {
    for (final v in DayStatus.values) {
      if (v.name == name) return v;
    }
    return DayStatus.off;
  }

  static SlipExtraCategory _catFromName(String? name) {
    for (final v in SlipExtraCategory.values) {
      if (v.name == name) return v;
    }
    return SlipExtraCategory.tunjTidakTetap;
  }
}