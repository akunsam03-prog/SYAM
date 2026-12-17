import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../engine/finger_parser.dart';
import '../engine/payroll_engine.dart';
import 'ts_pdf_generator.dart';
import '../engine/brand_store.dart';

class SlipPdfGenerator {
  static const List<String> _monthsIndo = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  static String _fmtDateIndo(DateTime d) =>
      '${d.day} ${_monthsIndo[d.month - 1]} ${d.year}';

  static String _rp(int v) {
    if (v == 0) return '-';
    final s = TsPdfGenerator.fmtRpNum(v.abs());
    return v < 0 ? '($s)' : s;
  }

  static String _rpNeg(int v) {
    if (v == 0) return '-';
    return '(${TsPdfGenerator.fmtRpNum(v.abs())})';
  }

  static String _bpjsPctLabel(int extraDeps, TariffConfig tariff) {
    final pct = tariff.effectiveBpjsKesPct(extraDeps);
    if ((pct - pct.roundToDouble()).abs() < 0.001) {
      return '${pct.round()}%';
    }
    return '${pct.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}%';
  }

  static pw.Page buildSlipPage(
    EmployeePackage pkg,
    SlipCalculation calc, {
    TariffConfig tariff = const TariffConfig(),
  }) {
    final start = pkg.days.isNotEmpty ? pkg.days.first.date : DateTime.now();
    final end = pkg.days.isNotEmpty ? pkg.days.last.date : DateTime.now();
    final periodText = '${_fmtDateIndo(start)} S/D ${_fmtDateIndo(end)}';
    final logoBytes = BrandStore.instance.logoBytes;
    final stampBytes = BrandStore.instance.stampSigBytes;
    final signerName = BrandStore.instance.signerName;
    final signerRole = BrandStore.instance.signerRole;
    final rosterText = pkg.rosterType == RosterType.roster63 ? '6:3' : '5:2';
    final bpjsLabel = _bpjsPctLabel(pkg.bpjsKesExtraDeps, tariff);

    final base = pw.TextStyle(fontSize: 7.3, color: PdfColors.black);
    final bold = pw.TextStyle(
      fontSize: 7.3,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.black,
    );
    final secStyle = pw.TextStyle(
      fontSize: 7.5,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.black,
      decoration: pw.TextDecoration.underline,
    );
    final fillGrey = PdfColor.fromHex('#EEEEEE');
    final fillPeach = PdfColor.fromHex('#FDE6D2');
    final blueText = PdfColor.fromHex('#0D47A1');

    pw.Widget metaRow(String label, String val, {bool boldVal = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 1.2),
        child: pw.Row(
          children: [
            pw.SizedBox(width: 72),
            pw.SizedBox(width: 170, child: pw.Text(label, style: base)),
            pw.SizedBox(width: 12, child: pw.Text(':', style: base)),
            pw.Expanded(
              child: pw.Text(val, style: boldVal ? bold : base),
            ),
          ],
        ),
      );
    }

    pw.Widget slipRow(
      String label,
      String valStr, {
      bool isBold = false,
      bool showPlus = false,
      bool underlineRight = false,
      bool boxedRight = false,
      PdfColor? bg,
      PdfColor? textColor,
    }) {
      final st = pw.TextStyle(
        fontSize: 7.3,
        fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: textColor ?? PdfColors.black,
      );
      return pw.Container(
        color: bg,
        padding: const pw.EdgeInsets.symmetric(vertical: 1.1, horizontal: 2),
        child: pw.Row(
          children: [
            pw.SizedBox(width: 14),
            pw.Expanded(child: pw.Text(label, style: st)),
            pw.SizedBox(width: 26, child: pw.Text('-->', style: base)),
            pw.SizedBox(
              width: 14,
              child: pw.Text(showPlus ? '+' : '', style: bold, textAlign: pw.TextAlign.center),
            ),
            pw.Container(
              width: 112,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              decoration: boxedRight
                  ? pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 1.0))
                  : (underlineRight
                      ? const pw.BoxDecoration(
                          border: pw.Border(
                            bottom: pw.BorderSide(color: PdfColors.black, width: 0.7),
                          ),
                        )
                      : null),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Rp', style: st),
                  pw.Text(valStr, style: st),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(30, 18, 30, 16),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, mainAxisSize: pw.MainAxisSize.min, children: [if (logoBytes != null) pw.Padding(padding: const pw.EdgeInsets.only(right: 8), child: pw.Image(pw.MemoryImage(logoBytes), width: 48, height: 38, fit: pw.BoxFit.contain)), pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'PT. MITRA MANAJEMEN INDONESIA',
                      style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      'Graha Mitra, Jl. Bintaro Raya No.19A Kebayoran Lama Selatan',
                      style: pw.TextStyle(fontSize: 7.0, color: PdfColor.fromHex('#1565C0')),
                    ),
                    pw.Text(
                      'Jakarta Selatan 12240',
                      style: pw.TextStyle(fontSize: 7.0, color: PdfColor.fromHex('#1565C0')),
                    ),
                    pw.Text(
                      'Site Asam - Asam : adminos.asamasam@arutmin.com',
                      style: pw.TextStyle(fontSize: 7.0, color: PdfColor.fromHex('#1565C0')),
                    ),
                  ],
                )]),
                pw.Container(
                  width: 155,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.black, width: 1.0),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Container(
                        width: double.infinity,
                        padding: const pw.EdgeInsets.symmetric(vertical: 3),
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(
                            bottom: pw.BorderSide(color: PdfColors.black, width: 0.7),
                          ),
                        ),
                        child: pw.Text(
                          'Nomor Kontrak / ID Karyawan',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 5),
                        child: pw.Text(
                          pkg.contractNo.isNotEmpty ? pkg.contractNo : pkg.userId,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 4),
            pw.Divider(thickness: 1.2, color: PdfColors.black),
            pw.SizedBox(height: 6),

            // Title Period
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    'SLIP GAJI PERIODE',
                    style: pw.TextStyle(
                      fontSize: 9.0,
                      fontWeight: pw.FontWeight.bold,
                      decoration: pw.TextDecoration.underline,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    periodText,
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      decoration: pw.TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 6),

            // Employee Identity
            metaRow('Nama Karyawan/Employee Name', pkg.fullName.toUpperCase(), boldVal: true),
            metaRow('Lokasi Kerja/Location', pkg.location),
            metaRow('Jabatan/Position', pkg.position),
            metaRow('Kategori/Level', pkg.level),
            metaRow('Roster Kerja', rosterText),
            metaRow('Status Pernikahan/Marital Status', '${pkg.maritalStatus} (TER ${calc.pphCategory})'),
            metaRow('NPWP', pkg.npwp.isEmpty ? '0,00' : pkg.npwp),
            metaRow(
              'Nama Bank & Nomor Rekening',
              '${pkg.bankName}   Nomor : ${pkg.bankAccount.isEmpty ? '-' : pkg.bankAccount}',
            ),

            pw.SizedBox(height: 4),
            pw.Divider(thickness: 1.2, color: PdfColors.black),
            pw.SizedBox(height: 6),

            // 1. KEHADIRAN & JAM KERJA
            pw.Text('1.  KEHADIRAN & JAM KERJA KARYAWAN', style: secStyle),
            pw.SizedBox(height: 4),
            pw.Row(
              children: [
                pw.SizedBox(width: 14),
                pw.SizedBox(width: 215, child: pw.Text('-   Jumlah Kehadiran Bulan ini', style: base)),
                pw.Text(':   ', style: base),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 1),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(color: PdfColors.black, width: 0.7)),
                  ),
                  child: pw.Text('${calc.workDays}  Hari', style: bold),
                ),
              ],
            ),
            pw.SizedBox(height: 3),
            pw.Row(
              children: [
                pw.SizedBox(width: 14),
                pw.SizedBox(width: 215, child: pw.Text('-   Jumlah Jam Kerja Lembur Bulan ini', style: base)),
                pw.Text(':   ', style: base),
                pw.Text(
                  '${calc.otUnits.toStringAsFixed(2).replaceAll('.', ',')}   Jam',
                  style: bold,
                ),
              ],
            ),

            pw.SizedBox(height: 6),

            // 2. PENGHASILAN TETAP/BULAN
            pw.Row(
              children: [
                pw.Expanded(child: pw.Text('2.  PENGHASILAN TETAP/BULAN', style: secStyle)),
                pw.SizedBox(width: 100, child: pw.Text('Full', style: bold, textAlign: pw.TextAlign.center)),
                pw.SizedBox(width: 90, child: pw.Text('Prorata', style: bold, textAlign: pw.TextAlign.center)),
                pw.SizedBox(width: 112, child: pw.Text('Diff/Revision', style: bold, textAlign: pw.TextAlign.center)),
              ],
            ),
            pw.SizedBox(height: 3),
            pw.Row(
              children: [
                pw.SizedBox(width: 14),
                pw.Expanded(child: pw.Text('-   Gaji Pokok/Basic Salary', style: base)),
                pw.SizedBox(width: 20, child: pw.Text('-->', style: base)),
                pw.Container(
                  width: 100,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 0.8)),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [pw.Text('Rp', style: bold), pw.Text(_rp(calc.basicFull), style: bold)],
                  ),
                ),
                pw.Container(
                  width: 90,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 0.8)),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Rp', style: pw.TextStyle(fontSize: 7.3, color: PdfColors.red900)),
                      pw.Text(_rp(calc.prorataDeduction), style: pw.TextStyle(fontSize: 7.3, color: PdfColors.red900)),
                    ],
                  ),
                ),
                pw.Container(
                  width: 112,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 0.8)),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [pw.Text('Rp', style: bold), pw.Text(_rp(calc.basicEffective), style: bold)],
                  ),
                ),
              ],
            ),
            slipRow('-   Tunj.Tetap/Bulan', _rp(calc.tunjTetap)),
            slipRow('-   Total Penghasilan Tetap/Bulan', _rp(calc.totalTetap), bg: fillGrey, isBold: true),
            slipRow(
              '-   Jamsostek Perusahaan = 5.74%(Fasilitas)',
              _rp(calc.jamsostekPerusahaan),
              showPlus: true,
              underlineRight: true,
            ),
            slipRow('-   Jumlah', _rp(calc.jumlahBagian2), isBold: true),

            pw.SizedBox(height: 5),

            // 3. PENGHASILAN TAMBAHAN/BULAN
            pw.Text('3.  PENGHASILAN TAMBAHAN/BULAN', style: secStyle),
            pw.SizedBox(height: 3),
            slipRow('-   Upah Lembur Bulan ini', _rp(calc.upahLembur), isBold: true),
            slipRow('-   Tunjangan Tidak Tetap(Lainnya)', _rp(calc.tunjTidakTetap), showPlus: true, underlineRight: true),
            slipRow('-   Jumlah', _rp(calc.jumlahBagian3), isBold: true),

            pw.SizedBox(height: 5),

            // 4. TOTAL PENGHASILAN KOTOR BULAN INI
            pw.Container(
              color: fillGrey,
              padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 2),
              child: pw.Row(
                children: [
                  pw.Expanded(child: pw.Text('4.  TOTAL PENGHASILAN KOTOR BULAN INI', style: secStyle)),
                  pw.SizedBox(width: 40, child: pw.Text('-->', style: bold)),
                  pw.Container(
                    width: 112,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 1.2)),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [pw.Text('Rp', style: bold), pw.Text(_rp(calc.totalKotor), style: bold)],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 5),

            // 5. PENGHASILAN TIDAK TETAP/LAINNYA
            pw.Text('5.  PENGHASILAN TIDAK TETAP/LAINNYA', style: secStyle),
            pw.SizedBox(height: 3),
            slipRow('-   THRK', _rp(calc.thrk), bg: fillPeach, textColor: blueText),
            slipRow('-   Rapel Over Time', _rp(calc.rapelOt), bg: fillGrey, textColor: blueText),
            slipRow('-   Kompensasi PKWT', _rp(calc.kompensasiPkwt), textColor: blueText),
            slipRow('-   Koreksi Kekurangan / Kelebihan', _rp(calc.koreksi), bg: fillPeach, textColor: blueText),
            slipRow(
              '-   ${calc.bonusDisplayLabel}',
              _rp(calc.bonusTotal),
              bg: fillGrey,
              showPlus: true,
              underlineRight: true,
              textColor: blueText,
            ),
            slipRow('-   Jumlah', _rp(calc.jumlahBagian5), boxedRight: true, isBold: true, textColor: blueText),

            pw.SizedBox(height: 5),

            // 6. POTONGAN
            pw.Text('6.  POTONGAN', style: secStyle),
            pw.SizedBox(height: 3),
            slipRow(
              '-   Pajak Penghasilan(+ Bonus/THR/Annual Leave/Penghsln.Lainnya)',
              (calc.pph21 < 0 ? TsPdfGenerator.fmtRpNum(calc.pph21.abs()) : _rpNeg(calc.pph21)),
              isBold: true,
            ),
            slipRow('-   Potongan Pinjaman', _rpNeg(calc.potonganPinjaman)),
            slipRow('-   Iuran Jamsostek-Karyawan = 2%', _rpNeg(calc.iuranJamsostekKaryawan)),
            slipRow('-   Iuran BPJS Kes-Karyawan = $bpjsLabel', _rpNeg(calc.iuranBpjsKesKaryawan)),
            slipRow('-   Correction/Revision(Jamsostek-Perusahaan = 5.74%)', _rpNeg(calc.jamsostekPerusahaan)),
            slipRow(
              '-   Correction/Revision(THR yang sudah dibayarkan)',
              _rpNeg(calc.potonganThrDibayar),
              showPlus: true,
              underlineRight: true,
            ),
            slipRow('-   Jumlah', (calc.totalPotongan < 0 ? TsPdfGenerator.fmtRpNum(calc.totalPotongan.abs()) : _rpNeg(calc.totalPotongan)), boxedRight: true, isBold: true),

            pw.SizedBox(height: 6),

            // 7. TOTAL PENGHASILAN BERSIH BULAN INI
            pw.Container(
              color: fillGrey,
              padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 2),
              child: pw.Row(
                children: [
                  pw.Expanded(child: pw.Text('7.  TOTAL PENGHASILAN BERSIH BULAN INI', style: secStyle)),
                  pw.SizedBox(width: 40, child: pw.Text('-->', style: bold)),
                  pw.Container(
                    width: 112,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 1.3)),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [pw.Text('Rp', style: bold), pw.Text(_rp(calc.totalBersih), style: bold)],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 6),
            pw.Divider(thickness: 1.4, color: PdfColors.black),
            pw.SizedBox(height: 6),

            // Signature Row
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.only(left: 24),
                  child: pw.Column(
                    children: [
                      pw.Text('Prepared by,', style: base),
                      pw.SizedBox(height: 4),
                      if (stampBytes != null)
                        pw.Image(
                          pw.MemoryImage(stampBytes),
                          width: 96,
                          height: 46,
                          fit: pw.BoxFit.contain,
                        )
                      else
                        pw.SizedBox(height: 36),
                      pw.SizedBox(height: 2),
                      pw.Text(signerName, style: bold, textAlign: pw.TextAlign.center),
                      pw.Container(
                        width: 115,
                        margin: const pw.EdgeInsets.only(top: 2),
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 0.7)),
                        ),
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(signerRole, style: base, textAlign: pw.TextAlign.center),
                      ),
                    ],
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.only(right: 24),
                  child: pw.Column(
                    children: [
                      pw.Text('Received by,', style: base),
                      pw.SizedBox(height: 36),
                      pw.Container(
                        width: 110,
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 0.7)),
                        ),
                        padding: const pw.EdgeInsets.only(top: 3),
                        child: pw.Text('Karyawan', style: base, textAlign: pw.TextAlign.center),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static Future<Uint8List> generateFinalPacketPdf(
    EmployeePackage pkg,
    SlipCalculation calc, {
    TariffConfig tariff = const TariffConfig(),
  }) async {
    final doc = pw.Document();
    doc.addPage(buildSlipPage(pkg, calc, tariff: tariff));
    doc.addPage(TsPdfGenerator.buildTsPage(pkg));
    return doc.save();
  }
}