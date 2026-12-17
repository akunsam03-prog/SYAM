import 'dart:math' as math;
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../engine/finger_parser.dart';
import '../engine/payroll_engine.dart';
import '../engine/brand_store.dart';

class TsPdfGenerator {
  static const List<String> _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _daysIndo = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
  ];

  static String fmtDateShort(DateTime d) {
    final yy = (d.year % 100).toString().padLeft(2, '0');
    return '${d.day}-${_monthsShort[d.month - 1]}-$yy';
  }

  static String dayNameIndo(DateTime d) => _daysIndo[d.weekday - 1];

  static String fmtDec(double v, {bool dashZero = true}) {
    if (dashZero && v.abs() < 0.001) return '-';
    return v.toStringAsFixed(2).replaceAll('.', ',');
  }

  static String fmtDecCompact(double v) {
    if ((v - v.roundToDouble()).abs() < 0.001) {
      return v.round().toString();
    }
    return v.toStringAsFixed(1).replaceAll('.', ',');
  }

  static String fmtRpNum(int v) {
    final s = v.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rev = s.length - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1) buf.write('.');
    }
    return buf.toString();
  }

  static String statusLabel(DayRecord d, RosterType roster) {
    switch (d.status) {
      case DayStatus.off:
        return 'Off';
      case DayStatus.lembur:
        return 'Lembur';
      case DayStatus.cuti:
        return 'Cuti';
      case DayStatus.izin:
        return 'Izin';
      case DayStatus.sakit:
        return 'Sakit';
      case DayStatus.siang:
      case DayStatus.malam:
        if (roster == RosterType.roster63 && d.dayInBlock > 0) {
          return 'Hari ke-${d.dayInBlock}';
        }
        return 'Kerja';
    }
  }

  static PdfColor statusBgColor(DayStatus status) {
    switch (status) {
      case DayStatus.off:
        return PdfColor.fromHex('#1F788C');
      case DayStatus.lembur:
        return PdfColor.fromHex('#FDE047');
      case DayStatus.cuti:
      case DayStatus.izin:
      case DayStatus.sakit:
        return PdfColor.fromHex('#FED7AA');
      case DayStatus.siang:
      case DayStatus.malam:
        return PdfColors.white;
    }
  }

  static String fmtClockDisplay(DayRecord d) {
    if (!d.isWorkDay) return '';
    final v = d.displayIn;
    if (v != null && v.isNotEmpty) return v.replaceAll(':', ',').replaceAll('.', ',');
    return d.status == DayStatus.malam ? '19,00' : '7,00';
  }

  static String fmtClockOutDisplay(DayRecord d) {
    if (!d.isWorkDay) return '';
    final v = d.displayOut;
    if (v != null && v.isNotEmpty) return v.replaceAll(':', ',').replaceAll('.', ',');
    return d.status == DayStatus.malam ? '7,00' : '19,00';
  }

  static pw.Page buildTsPage(EmployeePackage pkg) {
    final logoBytes = BrandStore.instance.logoBytes;
    final days = pkg.days;
    final rosterText = pkg.rosterType == RosterType.roster63 ? '6:3' : '5:2';

    double sumWork = 0;
    double sumNormal = 0;
    double sumOt = 0;
    double sumX15 = 0;
    double sumX2 = 0;
    double sumX3 = 0;
    double sumX4 = 0;
    int sumHadir = 0;

    for (final d in days) {
      sumWork += d.ot.workHours;
      sumNormal += d.ot.normalHours;
      sumOt += d.ot.otHours;
      sumX15 += d.ot.x15;
      sumX2 += d.ot.x2;
      sumX3 += d.ot.x3;
      sumX4 += d.ot.x4;
      if (d.isWorkDay) sumHadir++;
    }

    final u15 = sumX15 * 1.5;
    final u2 = sumX2 * 2.0;
    final u3 = sumX3 * 3.0;
    final u4 = sumX4 * 4.0;
    final totalUnits = u15 + u2 + u3 + u4;
    final basicEff = math.max(0, pkg.basicSalary - pkg.prorataDeduction);
    final hourlyRate = (basicEff / 173.0).round();
    final totalLemburPay = PayrollEngine.calcOvertimePay(basicEff, totalUnits);

    final baseStyle = pw.TextStyle(fontSize: 7.2, color: PdfColors.black);
    final boldStyle = pw.TextStyle(
      fontSize: 7.2,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.black,
    );

    pw.Widget cell(
      String text, {
      pw.Alignment align = pw.Alignment.center,
      bool bold = false,
      PdfColor? bg,
      PdfColor? textColor,
    }) {
      return pw.Container(
        color: bg,
        alignment: align,
        padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.2),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 6.9,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: textColor ?? PdfColors.black,
          ),
        ),
      );
    }

    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 20),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 4,
                  child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, mainAxisSize: pw.MainAxisSize.min, children: [if (logoBytes != null) pw.Padding(padding: const pw.EdgeInsets.only(right: 6), child: pw.Image(pw.MemoryImage(logoBytes), width: 38, height: 30, fit: pw.BoxFit.contain)), pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Graha Mitra, Jl. Bintaro Raya No.19A',
                        style: pw.TextStyle(
                          fontSize: 6.8,
                          color: PdfColor.fromHex('#1565C0'),
                        ),
                      ),
                      pw.Text(
                        'Kebayoran Lama Selatan Jakarta Selatan 12240',
                        style: pw.TextStyle(
                          fontSize: 6.8,
                          color: PdfColor.fromHex('#1565C0'),
                        ),
                      ),
                    ],
                  )]),
                ),
                pw.Expanded(
                  flex: 6,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'PT. MITRA MANAJEMEN INDONESIA',
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'TIME SHEET',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(flex: 2, child: pw.SizedBox()),
              ],
            ),
            pw.SizedBox(height: 8),

            // Metadata A-F
            ...[
              ('A', 'Nama Karyawan', pkg.fullName.toUpperCase(), true),
              ('B', 'Status Karyawan', pkg.maritalStatus, false),
              ('C', 'Posisi (Jabatan)', pkg.position, false),
              ('D', 'Grade / Level', pkg.level, false),
              ('E', 'Rooster', rosterText, true),
              ('F', 'Periode Kontrak', pkg.contractNo, false),
            ].map((row) {
              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 1.5),
                child: pw.Row(
                  children: [
                    pw.SizedBox(width: 24, child: pw.Text(row.$1, style: baseStyle)),
                    pw.SizedBox(width: 115, child: pw.Text(row.$2, style: baseStyle)),
                    pw.SizedBox(width: 12, child: pw.Text(':', style: baseStyle)),
                    pw.Text(row.$3, style: row.$4 ? boldStyle : baseStyle),
                  ],
                ),
              );
            }),

            pw.SizedBox(height: 6),

            // Daily Table
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.black, width: 0.55),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.35),
                1: pw.FlexColumnWidth(1.05),
                2: pw.FlexColumnWidth(1.25),
                3: pw.FlexColumnWidth(0.95),
                4: pw.FlexColumnWidth(0.95),
                5: pw.FlexColumnWidth(1.0),
                6: pw.FlexColumnWidth(1.0),
                7: pw.FlexColumnWidth(1.0),
                8: pw.FlexColumnWidth(0.75),
                9: pw.FlexColumnWidth(0.75),
                10: pw.FlexColumnWidth(0.75),
                11: pw.FlexColumnWidth(0.75),
                12: pw.FlexColumnWidth(0.95),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    cell('Date', bold: true),
                    cell('Hari', bold: true),
                    cell('Hari kerja', bold: true),
                    cell('Jam Masuk', bold: true),
                    cell('Jam Keluar', bold: true),
                    cell('Jumlah Jam', bold: true),
                    cell('Jam Normal', bold: true),
                    cell('Jam Lembur', bold: true),
                    cell('x 1.5', bold: true),
                    cell('x 2', bold: true),
                    cell('x 3', bold: true),
                    cell('x 4', bold: true),
                    cell('Kehadiran', bold: true),
                  ],
                ),
                ...days.map((d) {
                  final bg = statusBgColor(d.status);
                  final stColor = d.status == DayStatus.off
                      ? PdfColors.white
                      : PdfColors.black;
                  return pw.TableRow(
                    children: [
                      cell(fmtDateShort(d.date)),
                      cell(dayNameIndo(d.date)),
                      cell(
                        statusLabel(d, pkg.rosterType),
                        bg: bg,
                        textColor: stColor,
                        bold: d.status == DayStatus.off || d.status == DayStatus.lembur,
                      ),
                      cell(fmtClockDisplay(d)),
                      cell(fmtClockOutDisplay(d)),
                      cell(fmtDec(d.ot.workHours, dashZero: false),
                          align: pw.Alignment.centerRight),
                      cell(fmtDec(d.ot.normalHours, dashZero: false),
                          align: pw.Alignment.centerRight),
                      cell(fmtDec(d.ot.otHours), align: pw.Alignment.centerRight),
                      cell(fmtDec(d.ot.x15), align: pw.Alignment.centerRight),
                      cell(fmtDec(d.ot.x2), align: pw.Alignment.centerRight),
                      cell(fmtDec(d.ot.x3), align: pw.Alignment.centerRight),
                      cell(fmtDec(d.ot.x4), align: pw.Alignment.centerRight),
                      cell(d.isWorkDay ? '1' : '-'),
                    ],
                  );
                }),
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    cell('TOTAL', bold: true),
                    cell(''),
                    cell(''),
                    cell(''),
                    cell(''),
                    cell(fmtDecCompact(sumWork), bold: true, align: pw.Alignment.centerRight),
                    cell(fmtDecCompact(sumNormal), bold: true, align: pw.Alignment.centerRight),
                    cell(fmtDecCompact(sumOt), bold: true, align: pw.Alignment.centerRight),
                    cell(fmtDecCompact(sumX15), bold: true, align: pw.Alignment.centerRight),
                    cell(fmtDecCompact(sumX2), bold: true, align: pw.Alignment.centerRight),
                    cell(fmtDecCompact(sumX3), bold: true, align: pw.Alignment.centerRight),
                    cell(fmtDecCompact(sumX4), bold: true, align: pw.Alignment.centerRight),
                    cell('$sumHadir', bold: true),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 10),

            // Bottom Summary Box
            pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.SizedBox(
                width: 300,
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.black, width: 0.6),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(1.2),
                    1: pw.FlexColumnWidth(0.55),
                    2: pw.FlexColumnWidth(0.85),
                    3: pw.FlexColumnWidth(1.0),
                    4: pw.FlexColumnWidth(1.9),
                  },
                  children: [
                    pw.TableRow(
                      children: [
                        cell('Jam Lembur / Jam =', bold: true, align: pw.Alignment.centerLeft),
                        cell('Rp', bold: true),
                        cell(fmtRpNum(hourlyRate), bold: true, align: pw.Alignment.centerRight),
                        cell(''),
                        cell('Total Lembur', bold: true),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        cell('1,5'),
                        cell('X'),
                        cell(fmtDecCompact(sumX15), align: pw.Alignment.centerRight),
                        cell(fmtDecCompact(u15), align: pw.Alignment.centerRight),
                        cell(''),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        cell('2'),
                        cell('X'),
                        cell(fmtDecCompact(sumX2), align: pw.Alignment.centerRight),
                        cell(fmtDecCompact(u2), align: pw.Alignment.centerRight),
                        cell(''),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        cell('3'),
                        cell('X'),
                        cell(fmtDecCompact(sumX3), align: pw.Alignment.centerRight),
                        cell(fmtDecCompact(u3), align: pw.Alignment.centerRight),
                        cell('Rp ${fmtRpNum(totalLemburPay)}',
                            bold: true, align: pw.Alignment.centerRight),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        cell('4'),
                        cell('X'),
                        cell(fmtDecCompact(sumX4), align: pw.Alignment.centerRight),
                        cell(fmtDecCompact(u4), align: pw.Alignment.centerRight),
                        cell(''),
                      ],
                    ),
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                      children: [
                        cell(''),
                        cell(''),
                        cell(sumOt.toStringAsFixed(1).replaceAll('.', ','),
                            bold: true, align: pw.Alignment.centerRight),
                        cell(totalUnits.toStringAsFixed(1).replaceAll('.', ','),
                            bold: true, align: pw.Alignment.centerRight),
                        cell(''),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static Future<Uint8List> generateTsPdfBytes(EmployeePackage pkg) async {
    final doc = pw.Document();
    doc.addPage(buildTsPage(pkg));
    return doc.save();
  }
}