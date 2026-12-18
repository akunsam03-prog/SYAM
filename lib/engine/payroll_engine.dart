import 'dart:math' as math;

enum RosterType { roster63, roster52 }

enum DayStatus { off, siang, malam, lembur, cuti, izin, sakit }

enum SlipExtraCategory {
  tunjTetap,
  tunjTidakTetap,
  thrk,
  rapelOt,
  kompensasiPkwt,
  koreksi,
  bonus,
  potonganPinjaman,
  potonganThrDibayar,
}

class TariffConfig {
  final double bpjsKesEmpPct;
  final double jamsEmpPct;
  final double jamsCompPct;
  final double pphBrutoAddPct;
  final int bpjsKesCap;
  final int jamsCap;
  final double terMultiplier;

  const TariffConfig({
    this.bpjsKesEmpPct = 1.0,
    this.jamsEmpPct = 3.0,
    this.jamsCompPct = 7.74,
    this.pphBrutoAddPct = 4.54,
    this.bpjsKesCap = 0,
    this.jamsCap = 0,
    this.terMultiplier = 1.0,
  });

  double effectiveBpjsKesPct(int extraDeps) {
    final deps = extraDeps.clamp(0, 10);
    return bpjsKesEmpPct + (deps * 1.0);
  }

  int calcBpjsKesKaryawan(int baseSalary, {int extraDeps = 0}) {
    final clean = math.max(0, baseSalary);
    final eff = bpjsKesCap > 0 ? math.min(clean, bpjsKesCap) : clean;
    return (eff * (effectiveBpjsKesPct(extraDeps) / 100.0)).round();
  }

  int calcJamsostekKaryawan(int baseSalary) {
    final clean = math.max(0, baseSalary);
    final eff = jamsCap > 0 ? math.min(clean, jamsCap) : clean;
    return (eff * (jamsEmpPct / 100.0)).round();
  }

  int calcJamsostekPerusahaan(int baseSalary) {
    final clean = math.max(0, baseSalary);
    final eff = jamsCap > 0 ? math.min(clean, jamsCap) : clean;
    return (eff * (jamsCompPct / 100.0)).round();
  }

  int calcTaxableBpjs(int baseSalary) {
    final clean = math.max(0, baseSalary);
    return (clean * (pphBrutoAddPct / 100.0)).round();
  }
}

class DayOtBreakdown {
  final double workHours;
  final double normalHours;
  final double otHours;
  final double x15;
  final double x2;
  final double x3;
  final double x4;
  final double otUnits;

  const DayOtBreakdown({
    this.workHours = 0,
    this.normalHours = 0,
    this.otHours = 0,
    this.x15 = 0,
    this.x2 = 0,
    this.x3 = 0,
    this.x4 = 0,
    this.otUnits = 0,
  });

  static const DayOtBreakdown zero = DayOtBreakdown();
}

class SlipExtraItem {
  final String id;
  final SlipExtraCategory category;
  final String label;
  final int amount;
  final double percentOfBasic;

  const SlipExtraItem({
    required this.id,
    required this.category,
    required this.label,
    this.amount = 0,
    this.percentOfBasic = 0.0,
  });
}

class SlipCalculation {
  final int workDays;
  final double otUnits;
  final int basicFull;
  final int prorataDeduction;
  final int basicEffective;
  final int tunjTetap;
  final int totalTetap;
  final int jamsostekPerusahaan;
  final int jumlahBagian2;
  final int upahLembur;
  final int tunjTidakTetap;
  final int jumlahBagian3;
  final int totalKotor;
  final int thrk;
  final int rapelOt;
  final int kompensasiPkwt;
  final int koreksi;
  final int bonusTotal;
  final String bonusDisplayLabel;
  final int jumlahBagian5;
  final int brutoPajak;
  final String pphCategory;
  final double pphRatePercent;
  final int pph21;
  final int pph21Auto;
  final bool isPph21Overridden;
  final int potonganPinjaman;
  final int iuranJamsostekKaryawan;
  final int iuranBpjsKesKaryawan;
  final int potonganThrDibayar;
  final int totalPotongan;
  final int totalBersih;

  const SlipCalculation({
    required this.workDays,
    required this.otUnits,
    required this.basicFull,
    required this.prorataDeduction,
    required this.basicEffective,
    required this.tunjTetap,
    required this.totalTetap,
    required this.jamsostekPerusahaan,
    required this.jumlahBagian2,
    required this.upahLembur,
    required this.tunjTidakTetap,
    required this.jumlahBagian3,
    required this.totalKotor,
    required this.thrk,
    required this.rapelOt,
    required this.kompensasiPkwt,
    required this.koreksi,
    required this.bonusTotal,
    required this.bonusDisplayLabel,
    required this.jumlahBagian5,
    required this.brutoPajak,
    required this.pphCategory,
    required this.pphRatePercent,
    required this.pph21,
    this.pph21Auto = 0,
    this.isPph21Overridden = false,
    required this.potonganPinjaman,
    required this.iuranJamsostekKaryawan,
    required this.iuranBpjsKesKaryawan,
    required this.potonganThrDibayar,
    required this.totalPotongan,
    required this.totalBersih,
  });
}

class PayrollEngine {
  static const Set<String> _fixedHolidays = {
    '01-01',
    '05-01',
    '06-01',
    '08-17',
    '12-25',
  };

  static const Set<String> _specificHolidays = {
    '2026-01-16', '2026-02-17', '2026-03-19', '2026-03-21', '2026-03-22',
    '2026-04-03', '2026-04-05', '2026-05-14', '2026-05-27', '2026-05-31',
    '2026-06-16', '2026-08-25',
    '2027-01-05', '2027-02-06', '2027-03-09', '2027-03-10', '2027-03-11',
    '2027-03-26', '2027-03-28', '2027-05-06', '2027-05-16', '2027-05-20',
    '2027-06-06', '2027-08-15', '2027-12-26',
  };

  static bool isNationalHoliday(DateTime date) {
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    final full = '${date.year}-$mm-$dd';
    return _fixedHolidays.contains('$mm-$dd') || _specificHolidays.contains(full);
  }

  static String resolveAutoTerCategory(String maritalStatus, {String fallback = 'B'}) {
    final norm = maritalStatus
        .toUpperCase()
        .replaceAll('/', '')
        .replaceAll('-', '')
        .replaceAll(' ', '');
    switch (norm) {
      case 'TK0':
      case 'TK1':
      case 'K0':
      case 'S0':
      case 'S1':
      case 'M0':
        return 'A';
      case 'TK2':
      case 'TK3':
      case 'K1':
      case 'K2':
      case 'S2':
      case 'S3':
      case 'M1':
      case 'M2':
        return 'B';
      case 'K3':
      case 'M3':
        return 'C';
      default:
        return fallback.isEmpty ? 'B' : fallback;
    }
  }

  static DayOtBreakdown computeDayOt({
    required DayStatus status,
    required RosterType rosterType,
    int dayInBlock = 1,
    num extraHours = 0,
    double? actualWorkHours,
  }) {
    final double extra = math.max(0.0, extraHours.toDouble());
    switch (status) {
      case DayStatus.off:
      case DayStatus.cuti:
      case DayStatus.izin:
      case DayStatus.sakit:
        return DayOtBreakdown.zero;

      case DayStatus.lembur:
        final totalH = (actualWorkHours != null && actualWorkHours > 0)
            ? actualWorkHours.clamp(1.0, 24.0)
            : (12.0 + extra);
        final x2 = math.min(7.0, totalH);
        final x3 = totalH > 7.0 ? math.min(1.0, totalH - 7.0) : 0.0;
        final x4 = totalH > 8.0 ? (totalH - 8.0) : 0.0;
        final units = (x2 * 2.0) + (x3 * 3.0) + (x4 * 4.0);
        return DayOtBreakdown(
          workHours: totalH,
          normalHours: 0,
          otHours: totalH,
          x15: 0,
          x2: x2,
          x3: x3,
          x4: x4,
          otUnits: units,
        );

      case DayStatus.siang:
        final double normal;
        final double baseOtH;
        if (rosterType == RosterType.roster52) {
          normal = 8.0;
          baseOtH = 2.0; // Sheet 52: 07-17 = 10j (8N+2L=3.5), 07-19 = 12j (8N+4L=7.5)
        } else {
          final isDay6 = dayInBlock == 6;
          normal = isDay6 ? 5.0 : 7.0;
          baseOtH = isDay6 ? 7.0 : 5.0;
        }
        final otH = baseOtH + extra;
        final x15 = math.min(1.0, otH);
        final rem1 = math.max(0.0, otH - x15);
        final x2 = math.min(7.0, rem1);
        final rem2 = math.max(0.0, rem1 - x2);
        final x3 = math.min(1.0, rem2);
        final x4 = math.max(0.0, rem2 - x3);
        return DayOtBreakdown(
          workHours: normal + otH,
          normalHours: normal,
          otHours: otH,
          x15: x15,
          x2: x2,
          x3: x3,
          x4: x4,
          otUnits: (x15 * 1.5) + (x2 * 2.0) + (x3 * 3.0) + (x4 * 4.0),
        );

      case DayStatus.malam:
        final isDay6 = rosterType == RosterType.roster63 && dayInBlock == 6;
        final normal = isDay6 ? 5.0 : 6.0;
        final baseOtH = isDay6 ? 7.0 : 6.0;
        final otH = baseOtH + extra;
        final x15 = math.min(1.0, otH);
        final rem1 = math.max(0.0, otH - x15);
        final x2 = math.min(7.0, rem1);
        final rem2 = math.max(0.0, rem1 - x2);
        final x3 = math.min(1.0, rem2);
        final x4 = math.max(0.0, rem2 - x3);
        return DayOtBreakdown(
          workHours: normal + otH,
          normalHours: normal,
          otHours: otH,
          x15: x15,
          x2: x2,
          x3: x3,
          x4: x4,
          otUnits: (x15 * 1.5) + (x2 * 2.0) + (x3 * 3.0) + (x4 * 4.0),
        );
    }
  }

  static int calcOvertimePay(int basicEffective, double totalOtUnits) {
    if (basicEffective <= 0 || totalOtUnits <= 0) return 0;
    return ((basicEffective / 173.0) * totalOtUnits).round();
  }

  static SlipCalculation calculateSlip({
    required int workDays,
    required double otUnits,
    required int basicFull,
    required String maritalStatus,
    int prorataDeduction = 0,
    int bpjsKesExtraDeps = 0,
    String? pphCategoryOverride,
    int? pph21Override,
    List<SlipExtraItem> extras = const [],
    TariffConfig tariff = const TariffConfig(),
  }) {
    final basicEff = math.max(0, basicFull - prorataDeduction);

    int resolveAmt(SlipExtraItem item) {
      if (item.percentOfBasic > 0.0) {
        return (basicEff * (item.percentOfBasic / 100.0)).round();
      }
      return item.amount;
    }

    int sumCat(SlipExtraCategory cat) => extras
        .where((e) => e.category == cat)
        .fold(0, (acc, e) => acc + resolveAmt(e));

    final tunjTetap = sumCat(SlipExtraCategory.tunjTetap);
    final totalTetap = math.max(0, basicEff + tunjTetap);
    final jamsComp = tariff.calcJamsostekPerusahaan(totalTetap);
    final jumlahBagian2 = totalTetap + jamsComp;

    final upahLembur = calcOvertimePay(basicEff, otUnits);
    final tunjTidakTetap = sumCat(SlipExtraCategory.tunjTidakTetap);
    final jumlahBagian3 = upahLembur + tunjTidakTetap;

    final totalKotor = jumlahBagian2 + jumlahBagian3;

    final thrk = sumCat(SlipExtraCategory.thrk);
    final rapelOt = sumCat(SlipExtraCategory.rapelOt);
    final kompensasi = sumCat(SlipExtraCategory.kompensasiPkwt);
    final koreksi = sumCat(SlipExtraCategory.koreksi);

    final bonusItems = extras
        .where((e) => e.category == SlipExtraCategory.bonus)
        .toList();
    final bonusTotal = bonusItems.fold(0, (acc, e) => acc + resolveAmt(e));
    String bonusLabel = 'Bonus';
    if (bonusItems.length == 1) {
      final b = bonusItems.first;
      if (b.percentOfBasic > 0.0) {
        final pctStr = '${b.percentOfBasic.toStringAsFixed(2).replaceAll('.', ',')}%';
        bonusLabel = b.label.contains('%')
            ? b.label
            : '${b.label.isEmpty ? 'Bonus' : b.label} ($pctStr)';
      } else {
        bonusLabel = b.label.isEmpty ? 'Bonus' : b.label;
      }
    } else if (bonusItems.length > 1) {
      bonusLabel = 'Bonus (${bonusItems.length} item)';
    }

    final jumlahBagian5 = thrk + rapelOt + kompensasi + koreksi + bonusTotal;

    final taxableBpjs = tariff.calcTaxableBpjs(totalTetap);
    final brutoPajak = math.max(0, totalTetap + jumlahBagian3 + jumlahBagian5 + taxableBpjs);
    final pphCat = (pphCategoryOverride != null && pphCategoryOverride.isNotEmpty)
        ? pphCategoryOverride
        : resolveAutoTerCategory(maritalStatus);
    final pphRate = lookupTerRate(brutoPajak, pphCat, multiplier: tariff.terMultiplier);
    final autoPph21 = (brutoPajak * (pphRate / 100.0)).round();
    final pph21 = pph21Override ?? autoPph21;

    final potPinjaman = extras
        .where((e) => e.category == SlipExtraCategory.potonganPinjaman)
        .fold(0, (acc, e) => acc + resolveAmt(e).abs());
    final potThr = extras
        .where((e) => e.category == SlipExtraCategory.potonganThrDibayar)
        .fold(0, (acc, e) => acc + resolveAmt(e).abs());

    final iuranJams = tariff.calcJamsostekKaryawan(totalTetap);
    final iuranBpjsKes = tariff.calcBpjsKesKaryawan(totalTetap, extraDeps: bpjsKesExtraDeps);

    final totalPotongan = pph21 + potPinjaman + iuranJams + iuranBpjsKes + jamsComp + potThr;
    final totalBersih = math.max(0, totalKotor + jumlahBagian5 - totalPotongan);

    return SlipCalculation(
      workDays: workDays,
      otUnits: otUnits,
      basicFull: basicFull,
      prorataDeduction: prorataDeduction,
      basicEffective: basicEff,
      tunjTetap: tunjTetap,
      totalTetap: totalTetap,
      jamsostekPerusahaan: jamsComp,
      jumlahBagian2: jumlahBagian2,
      upahLembur: upahLembur,
      tunjTidakTetap: tunjTidakTetap,
      jumlahBagian3: jumlahBagian3,
      totalKotor: totalKotor,
      thrk: thrk,
      rapelOt: rapelOt,
      kompensasiPkwt: kompensasi,
      koreksi: koreksi,
      bonusTotal: bonusTotal,
      bonusDisplayLabel: bonusLabel,
      jumlahBagian5: jumlahBagian5,
      brutoPajak: brutoPajak,
      pphCategory: pphCat,
      pphRatePercent: pphRate,
      pph21: pph21,
      pph21Auto: autoPph21,
      isPph21Overridden: pph21Override != null,
      potonganPinjaman: potPinjaman,
      iuranJamsostekKaryawan: iuranJams,
      iuranBpjsKesKaryawan: iuranBpjsKes,
      potonganThrDibayar: potThr,
      totalPotongan: totalPotongan,
      totalBersih: totalBersih,
    );
  }

  static double lookupTerRate(int gross, String category, {double multiplier = 1.0}) {
    final table = switch (category.toUpperCase()) {
      'A' => _terA,
      'C' => _terC,
      _ => _terB,
    };
    double baseRate = 34.0;
    for (final row in table) {
      if (gross <= row.$1) {
        baseRate = row.$2;
        break;
      }
    }
    return baseRate * multiplier;
  }

  static const List<(int, double)> _terA = [
    (5400000, 0.0), (5650000, 0.25), (5950000, 0.5), (6300000, 0.75),
    (6750000, 1.0), (7500000, 1.25), (8550000, 1.5), (9650000, 1.75),
    (10050000, 2.0), (10350000, 2.25), (10700000, 2.5), (11050000, 3.0),
    (11600000, 3.5), (12500000, 4.0), (13750000, 5.0), (15100000, 6.0),
    (16950000, 7.0), (19750000, 8.0), (24150000, 9.0), (26450000, 10.0),
    (28000000, 11.0), (30050000, 12.0), (32400000, 13.0), (35400000, 14.0),
    (39100000, 15.0), (43850000, 16.0), (47800000, 17.0), (51400000, 18.0),
    (56300000, 19.0), (62200000, 20.0), (68600000, 21.0), (77500000, 22.0),
    (89000000, 23.0), (103000000, 24.0), (125000000, 25.0), (157000000, 26.0),
    (206000000, 27.0), (337000000, 28.0), (454000000, 29.0), (550000000, 30.0),
    (695000000, 31.0), (910000000, 32.0), (1400000000, 33.0),
  ];

  static const List<(int, double)> _terB = [
    (6200000, 0.0), (6500000, 0.25), (6850000, 0.5), (7300000, 0.75),
    (9200000, 1.0), (10750000, 1.5), (11250000, 2.0), (11600000, 2.5),
    (12600000, 3.0), (13600000, 4.0), (14950000, 5.0), (16400000, 6.0),
    (18450000, 7.0), (21850000, 8.0), (26000000, 9.0), (27700000, 10.0),
    (29350000, 11.0), (31450000, 12.0), (33950000, 13.0), (37100000, 14.0),
    (41100000, 15.0), (45800000, 16.0), (49500000, 17.0), (53800000, 18.0),
    (58500000, 19.0), (64000000, 20.0), (71000000, 21.0), (80000000, 22.0),
    (93000000, 23.0), (109000000, 24.0), (129000000, 25.0), (163000000, 26.0),
    (211000000, 27.0), (374000000, 28.0), (459000000, 29.0), (555000000, 30.0),
    (704000000, 31.0), (957000000, 32.0), (1405000000, 33.0),
  ];

  static const List<(int, double)> _terC = [
    (6600000, 0.0), (6950000, 0.25), (7350000, 0.5), (7800000, 0.75),
    (8850000, 1.0), (9800000, 1.25), (10950000, 1.5), (11200000, 1.75),
    (12050000, 2.0), (12950000, 3.0), (14150000, 4.0), (15550000, 5.0),
    (17050000, 6.0), (19500000, 7.0), (22700000, 8.0), (26600000, 9.0),
    (28100000, 10.0), (30100000, 11.0), (32600000, 12.0), (35400000, 13.0),
    (38900000, 14.0), (43000000, 15.0), (47400000, 16.0), (51200000, 17.0),
    (55800000, 18.0), (60400000, 19.0), (66700000, 20.0), (74500000, 21.0),
    (83200000, 22.0), (95600000, 23.0), (110000000, 24.0), (134000000, 25.0),
    (169000000, 26.0), (221000000, 27.0), (390000000, 28.0), (463000000, 29.0),
    (561000000, 30.0), (709000000, 31.0), (965000000, 32.0), (1419000000, 33.0),
  ];
}