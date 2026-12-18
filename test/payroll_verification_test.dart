import 'package:flutter_test/flutter_test.dart';
import 'package:mmi_support/engine/payroll_engine.dart';

void main() {
  group('Verifikasi Silang TS Syahmani.pdf & 07. Slip_Syahmani.pdf', () {
    test('Angka Slip Gaji 7 Bagian + PPh 21 TER B cocok 100%', () {
      final calc = PayrollEngine.calculateSlip(
        workDays: 23,
        otUnits: 301.5,
        basicFull: 3843100,
        maritalStatus: 'M2',
        bpjsKesExtraDeps: 0,
        extras: const [
          SlipExtraItem(
            id: 'bonus_q2',
            category: SlipExtraCategory.bonus,
            label: 'Bonus Q2',
            percentOfBasic: 137.80,
          ),
        ],
      );

      expect(calc.basicEffective, 3843100);
      expect(calc.jamsostekPerusahaan, 297456);
      expect(calc.jumlahBagian2, 4140556);
      expect(calc.upahLembur, 6697657);
      expect(calc.totalKotor, 10838213);
      expect(calc.bonusTotal, 5295792);
      expect(calc.pphCategory, 'B');
      expect(calc.pphRatePercent, 6.0);
      expect(calc.pph21, 960662);
      expect(calc.iuranJamsostekKaryawan, 115293);
      expect(calc.iuranBpjsKesKaryawan, 38431);
      expect(calc.totalPotongan, 1411842);
      expect(calc.totalBersih, 14722163);
    });

    test('Aturan Unit OT 6:3 Lapangan & 5:2 Kantor cocok 100%', () {
      // 6:3 Lapangan
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.siang, rosterType: RosterType.roster63, dayInBlock: 1).otUnits,
        9.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.siang, rosterType: RosterType.roster63, dayInBlock: 6).otUnits,
        13.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.malam, rosterType: RosterType.roster63, dayInBlock: 2).otUnits,
        11.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.malam, rosterType: RosterType.roster63, dayInBlock: 6).otUnits,
        13.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.lembur, rosterType: RosterType.roster63).otUnits,
        33.0,
      );

      // 5:2 Kantor (Sheet 52: 07-17 = 8N+2L = 3.5, 07-19 = 8N+4L = 7.5, 07-07 = 8N+16L = 46.5)
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.siang, rosterType: RosterType.roster52, extraHours: 0).otUnits,
        3.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.siang, rosterType: RosterType.roster52, extraHours: 2).otUnits,
        7.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.siang, rosterType: RosterType.roster52, extraHours: 14).otUnits,
        46.5,
      );
      // 6:3 Siang bablas 24 jam (07-07 = 7N+17L -> x1.5=1, x2=7, x3=1, x4=8 = 50.5)
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.siang, rosterType: RosterType.roster63, dayInBlock: 1, extraHours: 12).otUnits,
        50.5,
      );
      expect(
        PayrollEngine.computeDayOt(status: DayStatus.lembur, rosterType: RosterType.roster52, actualWorkHours: 12).otUnits,
        33.0,
      );
    });

    test('Mapping Auto-TER & Tanggungan Tambahan BPJS Kes', () {
      expect(PayrollEngine.resolveAutoTerCategory('TK/0'), 'A');
      expect(PayrollEngine.resolveAutoTerCategory('M2'), 'B');
      expect(PayrollEngine.resolveAutoTerCategory('K/3'), 'C');

      const tariff = TariffConfig();
      expect(tariff.calcBpjsKesKaryawan(3843100, extraDeps: 0), 38431);
      expect(tariff.calcBpjsKesKaryawan(3843100, extraDeps: 2), 115293);
    });
  });
}