import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'finger_parser.dart';
import 'payroll_engine.dart';

class MasterEmployee {
  final String key;
  String userId;
  String fullName;
  String department;
  RosterType rosterType;
  Set<int> weeklyOffDays;
  DateTime? rosterAnchorDate;
  int basicSalary;
  String maritalStatus;
  int bpjsKesExtraDeps;
  String position;
  String level;
  String location;
  String npwp;
  String bankName;
  String bankAccount;
  String contractNo;
  String whatsappNumber;

  MasterEmployee({
    required this.key,
    required this.userId,
    required this.fullName,
    required this.department,
    required this.rosterType,
    required this.weeklyOffDays,
    this.rosterAnchorDate,
    this.basicSalary = 3843100,
    this.maritalStatus = 'M0',
    this.bpjsKesExtraDeps = 0,
    this.position = '',
    this.level = 'Non Staff',
    this.location = 'Kintap',
    this.npwp = '0,00',
    this.bankName = 'BNI',
    this.bankAccount = '',
    this.contractNo = '',
    this.whatsappNumber = '',
  });

  static String makeKey(String fullName) =>
      fullName.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

  static Set<int> offDaysFromStartWeekday(int startWeekday) {
    final off1 = ((startWeekday + 4) % 7) + 1;
    final off2 = ((startWeekday + 5) % 7) + 1;
    return {off1, off2};
  }

  Map<String, dynamic> toJson() => {
        'key': key,
        'userId': userId,
        'fullName': fullName,
        'department': department,
        'rosterType': rosterType == RosterType.roster63 ? '63' : '52',
        'weeklyOffDays': weeklyOffDays.toList()..sort(),
        'rosterAnchorDate': rosterAnchorDate?.toIso8601String(),
        'basicSalary': basicSalary,
        'maritalStatus': maritalStatus,
        'bpjsKesExtraDeps': bpjsKesExtraDeps,
        'position': position,
        'level': level,
        'location': location,
        'npwp': npwp,
        'bankName': bankName,
        'bankAccount': bankAccount,
        'contractNo': contractNo,
        'whatsappNumber': whatsappNumber,
      };

  factory MasterEmployee.fromJson(Map<String, dynamic> j) {
    final name = (j['fullName'] ?? '').toString();
    final rawOffs = (j['weeklyOffDays'] as List?)
            ?.map((e) => int.tryParse(e.toString()) ?? 6)
            .toSet() ??
        {DateTime.saturday, DateTime.sunday};
    return MasterEmployee(
      key: (j['key'] ?? makeKey(name)).toString(),
      userId: (j['userId'] ?? '').toString(),
      fullName: name,
      department: (j['department'] ?? '').toString(),
      rosterType: (j['rosterType'] ?? '52').toString() == '63'
          ? RosterType.roster63
          : RosterType.roster52,
      weeklyOffDays: rawOffs,
      rosterAnchorDate: j['rosterAnchorDate'] != null
          ? DateTime.tryParse(j['rosterAnchorDate'].toString())
          : null,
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
      whatsappNumber: (j['whatsappNumber'] ?? '').toString(),
    );
  }
}

class MasterStore extends ChangeNotifier {
  MasterStore._();
  static final MasterStore instance = MasterStore._();

  static const String _storageKey = 'mmi_master_employees_v1';
  final Map<String, MasterEmployee> _map = {};
  bool _initialized = false;

  List<MasterEmployee> get employees {
    final list = _map.values.toList()
      ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
    return list;
  }

  int get totalCount => _map.length;
  int get count63 =>
      _map.values.where((e) => e.rosterType == RosterType.roster63).length;
  int get count52 =>
      _map.values.where((e) => e.rosterType == RosterType.roster52).length;

  Future<void> init() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        _map.clear();
        for (final item in decoded) {
          final emp = MasterEmployee.fromJson(Map<String, dynamic>.from(item as Map));
          if (emp.fullName.isNotEmpty) {
            _map[emp.key] = emp;
          }
        }
      } catch (_) {}
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(employees.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  MasterEmployee? findByName(String fullName) =>
      _map[MasterEmployee.makeKey(fullName)];

  Future<void> upsert(MasterEmployee emp) async {
    _map[emp.key] = emp;
    await _persist();
    notifyListeners();
  }

  Future<void> deleteByKey(String key) async {
    _map.remove(key);
    await _persist();
    notifyListeners();
  }

  /// Sinkronisasi hasil import Excel dengan Data Master:
  /// - Jika karyawan sudah ada di Master -> terapkan roster & profil Master.
  /// - Jika karyawan belum ada -> rekam otomatis ke Master.
  Future<({int appliedFromMaster, int newlyRecorded})> syncFromImport(
    List<EmployeePackage> packages,
  ) async {
    int applied = 0;
    int recorded = 0;

    for (final pkg in packages) {
      final k = MasterEmployee.makeKey(pkg.fullName);
      final existing = _map[k];
      if (existing != null) {
        applyMasterToPackage(existing, pkg);
        applied++;
      } else {
        _map[k] = MasterEmployee(
          key: k,
          userId: pkg.userId,
          fullName: pkg.fullName,
          department: pkg.department,
          rosterType: pkg.rosterType,
          weeklyOffDays: Set<int>.from(pkg.weeklyOffDays),
          basicSalary: pkg.basicSalary,
          maritalStatus: pkg.maritalStatus,
          bpjsKesExtraDeps: pkg.bpjsKesExtraDeps,
          position: pkg.position,
          level: pkg.level,
          location: pkg.location,
          npwp: pkg.npwp,
          bankName: pkg.bankName,
          bankAccount: pkg.bankAccount,
          contractNo: pkg.contractNo,
        );
        recorded++;
      }
    }

    if (recorded > 0) {
      await _persist();
      notifyListeners();
    }
    return (appliedFromMaster: applied, newlyRecorded: recorded);
  }

  void applyMasterToPackage(MasterEmployee m, EmployeePackage pkg) {
    pkg.rosterType = m.rosterType;
    pkg.rosterAnchorDate = m.rosterAnchorDate;
    pkg.weeklyOffDays = (m.rosterType == RosterType.roster52 && m.rosterAnchorDate != null)
        ? MasterEmployee.offDaysFromStartWeekday(m.rosterAnchorDate!.weekday)
        : Set<int>.from(m.weeklyOffDays);
    pkg.basicSalary = m.basicSalary;
    pkg.maritalStatus = m.maritalStatus;
    pkg.bpjsKesExtraDeps = m.bpjsKesExtraDeps;
    pkg.position = m.position;
    pkg.level = m.level;
    pkg.location = m.location;
    pkg.npwp = m.npwp;
    pkg.bankName = m.bankName;
    pkg.bankAccount = m.bankAccount;
    pkg.contractNo = m.contractNo.isNotEmpty ? m.contractNo : pkg.userId;
    FingerParser.recomputePackage(pkg, resetManual: false);
  }

  Future<void> saveFromPackage(EmployeePackage pkg) async {
    final k = MasterEmployee.makeKey(pkg.fullName);
    final emp = _map[k] ??
        MasterEmployee(
          key: k,
          userId: pkg.userId,
          fullName: pkg.fullName,
          department: pkg.department,
          rosterType: pkg.rosterType,
          weeklyOffDays: Set<int>.from(pkg.weeklyOffDays),
        );
    emp.rosterType = pkg.rosterType;
    emp.rosterAnchorDate = pkg.rosterAnchorDate ?? emp.rosterAnchorDate;
    emp.weeklyOffDays = Set<int>.from(pkg.weeklyOffDays);
    emp.basicSalary = pkg.basicSalary;
    emp.maritalStatus = pkg.maritalStatus;
    emp.bpjsKesExtraDeps = pkg.bpjsKesExtraDeps;
    emp.position = pkg.position;
    emp.level = pkg.level;
    emp.location = pkg.location;
    emp.npwp = pkg.npwp;
    emp.bankName = pkg.bankName;
    emp.bankAccount = pkg.bankAccount;
    emp.contractNo = pkg.contractNo;
    await upsert(emp);
  }

  String exportToJsonString() {
    final payload = {
      'app': 'Support by Syam',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'employees': employees.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<({int added, int updated})> importFromJsonString(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    List<dynamic> rawList;
    if (decoded is Map && decoded['employees'] is List) {
      rawList = decoded['employees'] as List<dynamic>;
    } else if (decoded is List) {
      rawList = decoded;
    } else {
      throw const FormatException('Format JSON Master Karyawan tidak valid.');
    }

    int added = 0;
    int updated = 0;
    for (final item in rawList) {
      if (item is! Map) continue;
      final emp = MasterEmployee.fromJson(Map<String, dynamic>.from(item));
      if (emp.fullName.trim().isEmpty) continue;
      if (_map.containsKey(emp.key)) {
        updated++;
      } else {
        added++;
      }
      _map[emp.key] = emp;
    }
    await _persist();
    notifyListeners();
    return (added: added, updated: updated);
  }
}