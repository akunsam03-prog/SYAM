import 'dart:math' as math;
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'payroll_engine.dart';

class DayRecord {
  final DateTime date;
  final String? rawIn;
  final String? rawOut;
  final String? devIn;
  final String? devOut;
  final bool isFailedFinger;
  final bool isNationalHoliday;

  DayStatus status;
  int dayInBlock;
  double extraHours;
  String? editedIn;
  String? editedOut;
  String note;
  bool isManuallyEdited;
  DayOtBreakdown ot;

  DayRecord({
    required this.date,
    this.rawIn,
    this.rawOut,
    this.devIn,
    this.devOut,
    required this.isFailedFinger,
    required this.isNationalHoliday,
    required this.status,
    this.dayInBlock = 0,
    this.extraHours = 0.0,
    this.editedIn,
    this.editedOut,
    this.note = '',
    this.isManuallyEdited = false,
    this.ot = DayOtBreakdown.zero,
  });

  String? get displayIn => editedIn ?? rawIn;
  String? get displayOut => editedOut ?? rawOut;

  bool get isWorkDay =>
      status == DayStatus.siang ||
      status == DayStatus.malam ||
      status == DayStatus.lembur;
}

class EmployeePackage {
  final String userId;
  final String fullName;
  final String department;
  final RosterType autoDetectedRoster;
  RosterType rosterType;
  Set<int> weeklyOffDays;
  DateTime? rosterAnchorDate;
  final List<DayRecord> days;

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
  int prorataDeduction;
  int? pph21Override;
  List<SlipExtraItem> extras;

  EmployeePackage({
    required this.userId,
    required this.fullName,
    required this.department,
    required this.autoDetectedRoster,
    required this.rosterType,
    required this.weeklyOffDays,
    this.rosterAnchorDate,
    required this.days,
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
    this.prorataDeduction = 0,
    List<SlipExtraItem>? extras,
  }) : extras = extras ?? [];

  int get totalWorkDays => days.where((d) => d.isWorkDay).length;
  int get totalFailedFinger =>
      days.where((d) => d.isFailedFinger && !d.isManuallyEdited).length;
  int get totalNightShifts =>
      days.where((d) => d.status == DayStatus.malam).length;
  double get totalOtUnits =>
      days.fold(0.0, (sum, d) => sum + d.ot.otUnits);
  double get totalOtHours =>
      days.fold(0.0, (sum, d) => sum + d.ot.otHours);
  int get estimatedOvertimePay =>
      PayrollEngine.calcOvertimePay(
        math.max(0, basicSalary - prorataDeduction),
        totalOtUnits,
      );
}

class FingerImportResult {
  final String fileName;
  final String reportTitle;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final List<EmployeePackage> packages;

  const FingerImportResult({
    required this.fileName,
    required this.reportTitle,
    required this.periodStart,
    required this.periodEnd,
    required this.packages,
  });

  int get totalEmployees => packages.length;
  int get totalRoster63 =>
      packages.where((p) => p.rosterType == RosterType.roster63).length;
  int get totalRoster52 =>
      packages.where((p) => p.rosterType == RosterType.roster52).length;
  int get totalFailedFingerDays =>
      packages.fold(0, (s, p) => s + p.totalFailedFinger);
}

class FingerParser {
  static String? _cellText(Data? cell) {
    final v = cell?.value;
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s == '-') return null;
    return s;
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null) return null;
    final clean = raw.length >= 10 ? raw.substring(0, 10) : raw;
    final parsed = DateTime.tryParse(clean);
    if (parsed != null) return DateTime(parsed.year, parsed.month, parsed.day);
    final parts = clean.split(RegExp(r'[-/]'));
    if (parts.length == 3) {
      final a = int.tryParse(parts[0]);
      final b = int.tryParse(parts[1]);
      final c = int.tryParse(parts[2]);
      if (a != null && b != null && c != null) {
        if (a > 1900) return DateTime(a, b, c);
        if (c > 1900) return DateTime(c, b, a);
      }
    }
    return null;
  }

  static double? _parseHourDecimal(String? raw) {
    if (raw == null) return null;
    final norm = raw.replaceAll(':', '.').trim();
    final parts = norm.split('.');
    final h = int.tryParse(parts[0]);
    if (h == null) return null;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return h + (m / 60.0);
  }

  static bool _isNightIn(String? rawIn) {
    final h = _parseHourDecimal(rawIn);
    if (h == null) return false;
    return h >= 17.0 || h <= 4.0;
  }

  static double? _calcDurationHours(String? rawIn, String? rawOut) {
    final hIn = _parseHourDecimal(rawIn);
    final hOut = _parseHourDecimal(rawOut);
    if (hIn == null || hOut == null) return null;
    var diff = hOut - hIn;
    if (diff <= 0) diff += 24.0;
    return diff;
  }

  static FingerImportResult parseXlsx(Uint8List bytes, String fileName) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) {
      throw Exception('File Excel tidak memiliki sheet.');
    }
    final sheetName = excel.tables.keys.first;
    final sheet = excel.tables[sheetName]!;
    final rows = sheet.rows;
    if (rows.length < 3) {
      throw Exception('Data baris Excel terlalu sedikit.');
    }

    String reportTitle = _cellText(rows[0].isNotEmpty ? rows[0][0] : null) ?? sheetName;

    int headerIdx = 1;
    int colId = 0;
    int colName = 1;
    int colDept = 2;
    int colDate = 3;
    int colIn = 5;
    int colOut = 6;
    int colDevIn = 7;
    int colDevOut = 8;

    for (int r = 0; r < math.min(6, rows.length); r++) {
      final lower = rows[r].map((c) => (_cellText(c) ?? '').toLowerCase()).toList();
      final idxName = lower.indexWhere((s) => s.contains('fullname') || s.contains('nama'));
      final idxDate = lower.indexWhere((s) => s.contains('tanggal') || s == 'date');
      if (idxName != -1 && idxDate != -1) {
        headerIdx = r;
        colName = idxName;
        colDate = idxDate;
        final iId = lower.indexWhere((s) => s.contains('user id') || s == 'id');
        if (iId != -1) colId = iId;
        final iDept = lower.indexWhere((s) => s.contains('depart'));
        if (iDept != -1) colDept = iDept;
        final iIn = lower.indexWhere((s) => s.contains('roster in') || s == 'in');
        if (iIn != -1) colIn = iIn;
        final iOut = lower.indexWhere((s) => s.contains('roster out') || s == 'out');
        if (iOut != -1) colOut = iOut;
        final iDIn = lower.indexWhere((s) => s.contains('dev in'));
        if (iDIn != -1) colDevIn = iDIn;
        final iDOut = lower.indexWhere((s) => s.contains('dev out'));
        if (iDOut != -1) colDevOut = iDOut;
        break;
      }
    }

    final Map<String, List<DayRecord>> grouped = {};
    final Map<String, String> ids = {};
    final Map<String, String> depts = {};
    DateTime? minDate;
    DateTime? maxDate;

    String? safeGet(List<Data?> row, int idx) =>
        (idx >= 0 && idx < row.length) ? _cellText(row[idx]) : null;

    for (int r = headerIdx + 1; r < rows.length; r++) {
      final row = rows[r];
      final name = safeGet(row, colName);
      final date = _parseDate(safeGet(row, colDate));
      if (name == null || date == null) continue;

      final uid = safeGet(row, colId) ?? '';
      final dept = safeGet(row, colDept) ?? '';
      final rawIn = safeGet(row, colIn);
      final rawOut = safeGet(row, colOut);
      final devIn = safeGet(row, colDevIn);
      final devOut = safeGet(row, colDevOut);

      final hasIn = rawIn != null;
      final hasOut = rawOut != null;
      final isFailed = (hasIn && !hasOut) || (!hasIn && hasOut);

      if (minDate == null || date.isBefore(minDate)) minDate = date;
      if (maxDate == null || date.isAfter(maxDate)) maxDate = date;

      ids[name] = uid;
      depts[name] = dept;
      grouped.putIfAbsent(name, () => []).add(
            DayRecord(
              date: date,
              rawIn: rawIn,
              rawOut: rawOut,
              devIn: devIn,
              devOut: devOut,
              isFailedFinger: isFailed,
              isNationalHoliday: PayrollEngine.isNationalHoliday(date),
              status: DayStatus.off,
            ),
          );
    }

    final packages = <EmployeePackage>[];
    final sortedNames = grouped.keys.toList()..sort();

    for (final name in sortedNames) {
      final days = grouped[name]!..sort((a, b) => a.date.compareTo(b.date));
      final hasNightShift = days.any((d) => _isNightIn(d.rawIn));
      final detectedRoster =
          hasNightShift ? RosterType.roster63 : RosterType.roster52;
      final offWeekdays = _inferWeeklyOffDays(days);

      final pkg = EmployeePackage(
        userId: ids[name] ?? '',
        fullName: name,
        department: depts[name] ?? '',
        autoDetectedRoster: detectedRoster,
        rosterType: detectedRoster,
        weeklyOffDays: offWeekdays,
        days: days,
        contractNo: ids[name] ?? '',
      );
      recomputePackage(pkg, resetManual: false);
      packages.add(pkg);
    }

    return FingerImportResult(
      fileName: fileName,
      reportTitle: reportTitle,
      periodStart: minDate,
      periodEnd: maxDate,
      packages: packages,
    );
  }

  static Set<int> _inferWeeklyOffDays(List<DayRecord> days) {
    final offCount = <int, int>{for (int w = 1; w <= 7; w++) w: 0};
    final workCount = <int, int>{for (int w = 1; w <= 7; w++) w: 0};

    for (final d in days) {
      final hasScan = d.rawIn != null || d.rawOut != null;
      if (hasScan) {
        workCount[d.date.weekday] = (workCount[d.date.weekday] ?? 0) + 1;
      } else {
        offCount[d.date.weekday] = (offCount[d.date.weekday] ?? 0) + 1;
      }
    }

    // Jika total hari kerja terlalu sedikit (< 10), fallback default Sabtu-Minggu
    final totalWorked = workCount.values.fold(0, (a, b) => a + b);
    if (totalWorked < 10) return {DateTime.saturday, DateTime.sunday};

    final ranked = List<int>.generate(7, (i) => i + 1)
      ..sort((a, b) {
        final cmp = (offCount[b] ?? 0).compareTo(offCount[a] ?? 0);
        if (cmp != 0) return cmp;
        // Preferensi tie-breaker: Minggu lalu Sabtu
        final aScore = (a == DateTime.sunday || a == DateTime.saturday) ? 1 : 0;
        final bScore = (b == DateTime.sunday || b == DateTime.saturday) ? 1 : 0;
        return bScore.compareTo(aScore);
      });

    final primary = ranked[0];
    final secondary = ranked[1];
    if ((offCount[primary] ?? 0) >= 2) {
      if ((offCount[secondary] ?? 0) >= 2) {
        return {primary, secondary};
      }
      // Cari hari bersebelahan (sebelum/sesudah primary) sebagai pasangan 2 hari off
      final nextDay = primary == 7 ? 1 : primary + 1;
      final prevDay = primary == 1 ? 7 : primary - 1;
      final partner =
          (offCount[nextDay] ?? 0) >= (offCount[prevDay] ?? 0) ? nextDay : prevDay;
      return {primary, partner};
    }
    return {DateTime.saturday, DateTime.sunday};
  }

  static int _inferRoster63Phase(List<DayRecord> days) {
    int bestOffset = 0;
    int bestScore = -999999;
    for (int offset = 0; offset < 9; offset++) {
      int score = 0;
      for (int i = 0; i < days.length; i++) {
        final hasScan = days[i].displayIn != null || days[i].displayOut != null;
        final pos = (i + offset) % 9;
        if (pos < 6) {
          score += hasScan ? 2 : -1;
        } else {
          score += !hasScan ? 3 : -2;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestOffset = offset;
      }
    }
    return bestOffset;
  }

  static double _calcExtraHours63(bool isNight, String? outStr) {
    final outH = _parseHourDecimal(outStr);
    if (outH == null) return 0;
    final effectiveOut = (!isNight && outH < 12.0) ? (outH + 24.0) : outH;
    final over = isNight ? (effectiveOut - 7.0) : (effectiveOut - 19.0);
    if (over < 0.5) return 0;
    return ((over * 2).round() / 2.0).clamp(0.0, 16.0);
  }

  static void recomputePackage(EmployeePackage pkg, {bool resetManual = false}) {
    final days = pkg.days;
    final anchor = pkg.rosterAnchorDate;
    final phase63 = (pkg.rosterType == RosterType.roster63 && anchor == null)
        ? _inferRoster63Phase(days)
        : 0;

    Set<int> effectiveOffDays52 = pkg.weeklyOffDays;
    if (pkg.rosterType == RosterType.roster52 && anchor != null) {
      final wd = anchor.weekday;
      effectiveOffDays52 = {((wd + 4) % 7) + 1, ((wd + 5) % 7) + 1};
    }

    for (int i = 0; i < days.length; i++) {
      final d = days[i];
      if (!d.isManuallyEdited || resetManual) {
        final hasScan = d.displayIn != null || d.displayOut != null;
        if (!hasScan) {
          d.status = DayStatus.off;
          d.dayInBlock = 0;
          d.extraHours = 0;
        } else if (pkg.rosterType == RosterType.roster52) {
          d.dayInBlock = 0;
          final isOffWeekday = effectiveOffDays52.contains(d.date.weekday);
          if (isOffWeekday || d.isNationalHoliday) {
            d.status = DayStatus.lembur;
            d.extraHours = 0;
          } else {
            d.status = DayStatus.siang;
            final outH = _parseHourDecimal(d.displayOut);
            if (outH != null) {
              final effectiveOut = outH < 12.0 ? (outH + 24.0) : outH;
              if (effectiveOut >= 17.5) {
                d.extraHours = math.max(0.0, ((effectiveOut - 17.0) * 2).round() / 2.0).clamp(0.0, 16.0);
              } else {
                d.extraHours = 0;
              }
            } else {
              d.extraHours = 0;
            }
          }
        } else {
          if (anchor != null) {
            final dUtc = DateTime.utc(d.date.year, d.date.month, d.date.day);
            final aUtc = DateTime.utc(anchor.year, anchor.month, anchor.day);
            final cycle18 = ((dUtc.difference(aUtc).inDays % 18) + 18) % 18;
            final isScheduledOff = (cycle18 >= 6 && cycle18 <= 8) || cycle18 >= 15;
            final isNightCal = cycle18 >= 9 && cycle18 <= 14;
            if (d.isNationalHoliday || isScheduledOff) {
              d.status = DayStatus.lembur;
              d.dayInBlock = 0;
              d.extraHours = _calcExtraHours63(_isNightIn(d.displayIn), d.displayOut);
            } else {
              d.dayInBlock = isNightCal ? (cycle18 - 9 + 1) : (cycle18 + 1);
              d.status = isNightCal ? DayStatus.malam : DayStatus.siang;
              d.extraHours = _calcExtraHours63(isNightCal, d.displayOut);
            }
          } else {
            final isNight = _isNightIn(d.displayIn);
            final pos = (i + phase63) % 9;
            final isScheduledOff = pos >= 6;
            if (d.isNationalHoliday || isScheduledOff) {
              d.status = DayStatus.lembur;
              d.dayInBlock = 0;
              d.extraHours = _calcExtraHours63(isNight, d.displayOut);
            } else {
              d.dayInBlock = pos + 1;
              d.status = isNight ? DayStatus.malam : DayStatus.siang;
              d.extraHours = _calcExtraHours63(isNight, d.displayOut);
            }
          }
        }
      }

      double? lemburHours;
      if (d.status == DayStatus.lembur && pkg.rosterType == RosterType.roster52) {
        final dur = _calcDurationHours(d.displayIn, d.displayOut);
        if (dur != null) {
          lemburHours = dur.round().toDouble().clamp(1.0, 24.0);
        }
      }

      d.ot = PayrollEngine.computeDayOt(
        status: d.status,
        rosterType: pkg.rosterType,
        dayInBlock: d.dayInBlock,
        extraHours: d.extraHours,
        actualWorkHours: lemburHours,
      );
    }
  }
}