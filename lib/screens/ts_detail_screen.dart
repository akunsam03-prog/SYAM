import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../engine/finger_parser.dart';
import '../engine/master_store.dart';
import '../engine/payroll_engine.dart';
import '../engine/session_store.dart';
import '../pdf/ts_pdf_generator.dart';
import '../theme/mmi_theme.dart';
import 'slip_final_screen.dart';

class TsDetailScreen extends StatefulWidget {
  final EmployeePackage package;

  const TsDetailScreen({super.key, required this.package});

  @override
  State<TsDetailScreen> createState() => _TsDetailScreenState();
}

class _TsDetailScreenState extends State<TsDetailScreen> {
  bool _exporting = false;

  EmployeePackage get pkg => widget.package;

  String _fmtRp(int v) {
    final s = v.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rev = s.length - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1) buf.write('.');
    }
    return 'Rp $buf';
  }

  Future<void> _downloadTsPdf() async {
    setState(() => _exporting = true);
    try {
      final bytes = await TsPdfGenerator.generateTsPdfBytes(pkg);
      final safeName = pkg.fullName.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'TS_$safeName.pdf',
      );
      await SessionStore.instance.recordExport(empName: pkg.fullName, empId: pkg.userId, productType: 'Produk 1 (TS)', fileName: 'TS_\.pdf');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal export PDF TS: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _toggleRoster() async {
    setState(() {
      pkg.rosterType = pkg.rosterType == RosterType.roster63
          ? RosterType.roster52
          : RosterType.roster63;
      FingerParser.recomputePackage(pkg, resetManual: false);
      SessionStore.instance.saveCurrent();
    });
    await MasterStore.instance.saveFromPackage(pkg);
  }

  Future<void> _resetAllEdits() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Semua Revisi Harian?'),
        content: const Text(
          'Semua perubahan manual pada tanggal akan dikembalikan ke hasil olahan data finger awal.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        for (final d in pkg.days) {
          d.isManuallyEdited = false;
          d.editedIn = null;
          d.editedOut = null;
          d.note = '';
        }
        FingerParser.recomputePackage(pkg, resetManual: true);
      });
    }
  }

  Future<void> _editDay(DayRecord day) async {
    DayStatus status = day.status;
    int dayInBlock = day.dayInBlock == 0 ? 1 : day.dayInBlock;
    double extraHours = day.extraHours;
    final initExtraJam = extraHours.floor();
    final initExtraMenit = ((extraHours - initExtraJam) * 60).round().clamp(0, 59);
    final extraJamCtrl = TextEditingController(text: initExtraJam.toString());
    final extraMenitCtrl = TextEditingController(text: initExtraMenit.toString());
        void syncExtraFromInputs() {
      final j = (int.tryParse(extraJamCtrl.text.trim()) ?? 0).clamp(0, 24);
      final m = (int.tryParse(extraMenitCtrl.text.trim()) ?? 0).clamp(0, 59);
      extraHours = j + (m / 60.0);
    }

    void syncExtraFromOutClock(String rawOut) {
      final match = RegExp(r'^(\d{1,2})[.:,](\d{2})
    final is63Init = pkg.rosterType == RosterType.roster63;
    String defaultInFor(DayStatus st) {
      if (st == DayStatus.malam) return '19.00';
      if (st == DayStatus.siang || st == DayStatus.lembur) return '07.00';
      return '';
    }
    String defaultOutFor(DayStatus st) {
      if (st == DayStatus.malam) return '07.00';
      if (st == DayStatus.lembur) return '19.00';
      if (st == DayStatus.siang) return is63Init ? '19.00' : '17.00';
      return '';
    }
    final initIn = (day.displayIn != null && day.displayIn!.isNotEmpty)
        ? day.displayIn!
        : defaultInFor(status);
    final initOut = (day.displayOut != null && day.displayOut!.isNotEmpty)
        ? day.displayOut!
        : defaultOutFor(status);
    final inCtrl = TextEditingController(text: initIn);
    final outCtrl = TextEditingController(text: initOut);
    final noteCtrl = TextEditingController(text: day.note);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final is63 = pkg.rosterType == RosterType.roster63;
          final showBlock = is63 &&
              (status == DayStatus.siang || status == DayStatus.malam);
          final showWorkInputs = status == DayStatus.siang ||
              status == DayStatus.malam ||
              status == DayStatus.lembur;

          final previewOt = PayrollEngine.computeDayOt(
            status: status,
            rosterType: pkg.rosterType,
            dayInBlock: showBlock ? dayInBlock : 0,
            extraHours: extraHours,
          );

          return AlertDialog(
            title: Text(
              'Revisi ${TsPdfGenerator.fmtDateShort(day.date)} (${TsPdfGenerator.dayNameIndo(day.date)})',
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (day.isFailedFinger)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFF59E0B)),
                        ),
                        child: Text(
                          'Anomali Gagal Finger: In=${day.rawIn ?? "-"} | Out=${day.rawOut ?? "-"}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    DropdownButtonFormField<DayStatus>(
                      initialValue: status,
                      decoration: const InputDecoration(
                        labelText: 'Status Hari Kerja',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: DayStatus.siang, child: Text('SIANG (Kerja)')),
                        DropdownMenuItem(value: DayStatus.malam, child: Text('MALAM (Shift Malam)')),
                        DropdownMenuItem(value: DayStatus.lembur, child: Text('LEMBUR (Hari Libur / Off)')),
                        DropdownMenuItem(value: DayStatus.off, child: Text('OFF')),
                        DropdownMenuItem(value: DayStatus.cuti, child: Text('CUTI')),
                        DropdownMenuItem(value: DayStatus.izin, child: Text('IZIN')),
                        DropdownMenuItem(value: DayStatus.sakit, child: Text('SAKIT')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setLocal(() {
                            status = v;
                            if (v == DayStatus.siang || v == DayStatus.malam || v == DayStatus.lembur) {
                              inCtrl.text = defaultInFor(v);
                              outCtrl.text = defaultOutFor(v);
                              syncExtraFromOutClock(outCtrl.text);
                            } else {
                              inCtrl.text = '';
                              outCtrl.text = '';
                              extraJamCtrl.text = '0';
                              extraMenitCtrl.text = '0';
                              extraHours = 0.0;
                            }
                          });
                        }
                      },
                    ),
                    if (showBlock) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: dayInBlock,
                        decoration: const InputDecoration(
                          labelText: 'Hari ke- (Blok Roster 6:3)',
                          border: OutlineInputBorder(),
                        ),
                        items: List.generate(
                          6,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(i + 1 == 6 ? 'Hari ke-6 (13,5 unit)' : 'Hari ke-${i + 1}'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) setLocal(() => dayInBlock = v);
                        },
                      ),
                    ],
                    if (showWorkInputs) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: inCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jam Masuk (cth 07.00)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: outCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jam Keluar (cth 19.00)',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (v) => setLocal(() => syncExtraFromOutClock(v)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            is63
                                ? 'Tambahan Lembur (+Jam & +Menit)'
                                : (status == DayStatus.siang
                                    ? 'Lembur Lewat Jam 17 (+Jam & +Menit)'
                                    : 'Tambahan Lembur (+Jam & +Menit)'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: extraJamCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: '+Jam (cth 3)',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (_) => setLocal(syncExtraFromInputs),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: extraMenitCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: '+Menit (0-59)',
                                    hintText: 'cth 30 / 15 / 45',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (_) => setLocal(syncExtraFromInputs),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final p in const [
                                ('+0', 0, 0),
                                ('+30m', 0, 30),
                                ('+1j', 1, 0),
                                ('+1j 30m', 1, 30),
                                ('+2j', 2, 0),
                                ('+3j 30m', 3, 30),
                              ])
                                ActionChip(
                                  label: Text(p.$1, style: const TextStyle(fontSize: 11.5)),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    setLocal(() {
                                      extraJamCtrl.text = p.$2.toString();
                                      extraMenitCtrl.text = p.$3.toString();
                                      syncExtraFromInputs();
                                    });
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Catatan Revisi (opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: MmiColors.primarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Preview Hitungan: Kerja ${_fmtHrs(previewOt.workHours)}j \u2022 Normal ${_fmtHrs(previewOt.normalHours)}j \u2022 Lembur ${_fmtHrs(previewOt.otHours)}j \u2022 OT = ${_fmtHrs(previewOt.otUnits)} unit',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: MmiColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan Revisi'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      setState(() {
        day.status = status;
        day.dayInBlock = (pkg.rosterType == RosterType.roster63 &&
                (status == DayStatus.siang || status == DayStatus.malam))
            ? dayInBlock
            : 0;
        day.extraHours = extraHours;
        day.editedIn = inCtrl.text.trim().isEmpty ? null : inCtrl.text.trim();
        day.editedOut = outCtrl.text.trim().isEmpty ? null : outCtrl.text.trim();
        day.note = noteCtrl.text.trim();
        day.isManuallyEdited = true;
        day.ot = PayrollEngine.computeDayOt(
          status: day.status,
          rosterType: pkg.rosterType,
          dayInBlock: day.dayInBlock,
          extraHours: day.extraHours,
        );
      });
      SessionStore.instance.saveCurrent();
    }
  }

    String _fmtHrs(double v) {
    if ((v - v.roundToDouble()).abs() < 0.005) return v.round().toString();
    final s = v.toStringAsFixed(2);
    if (s.endsWith('0')) return s.substring(0, s.length - 1);
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final basicEff = math.max(0, pkg.basicSalary - pkg.prorataDeduction);
    final hourly = (basicEff / 173.0).round();
    final is63 = pkg.rosterType == RosterType.roster63;

    double sumX15 = 0, sumX2 = 0, sumX3 = 0, sumX4 = 0;
    for (final d in pkg.days) {
      sumX15 += d.ot.x15;
      sumX2 += d.ot.x2;
      sumX3 += d.ot.x3;
      sumX4 += d.ot.x4;
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: MmiColors.primaryDark,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Produk 1 (TS) \u2022 ${pkg.fullName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              'ID ${pkg.userId} \u2022 ${is63 ? "6:3 Lapangan" : "5:2 Kantor"} \u2022 Gapok ${_fmtRp(pkg.basicSalary)}',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFD6E8FF)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Lanjut Produk 2 (Slip Final)',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SlipFinalScreen(package: pkg))),
            icon: const Icon(Icons.receipt_long_rounded),
          ),
          IconButton(
            tooltip: 'Reset semua revisi manual',
            onPressed: _resetAllEdits,
            icon: const Icon(Icons.restore_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: MmiColors.primaryDark,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              onPressed: _exporting ? null : _downloadTsPdf,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text(
                'Download PDF TS',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 12, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // KPI Summary Bar
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _kpiBox('Kehadiran', '${pkg.totalWorkDays} Hari', MmiColors.primary),
                        _kpiBox('Jam Lembur', '${pkg.totalOtHours.toStringAsFixed(1)} Jam', MmiColors.primaryDark),
                        _kpiBox('Total Unit OT', '${pkg.totalOtUnits.toStringAsFixed(1)} Unit', MmiColors.accent),
                        _kpiBox('Tarif / Jam', _fmtRp(hourly), MmiColors.textDark),
                        _kpiBox('Total Lembur', _fmtRp(pkg.estimatedOvertimePay), const Color(0xFF047857)),
                        ActionChip(
                          avatar: const Icon(Icons.swap_horiz_rounded, size: 16, color: MmiColors.primaryDark),
                          label: Text(
                            is63 ? 'Roster: 6:3 Lapangan' : 'Roster: 5:2 Kantor',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: MmiColors.primaryDark),
                          ),
                          backgroundColor: MmiColors.primarySoft,
                          onPressed: _toggleRoster,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: MmiColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: MmiColors.border),
                      ),
                      child: Text(
                        'Klik baris tanggal mana saja untuk revisi (Gagal Finger, Lembur, Cuti, Izin, Sakit, atau +Jam). Rincian pengali: x1,5=${_fmtHrs(sumX15)} | x2=${_fmtHrs(sumX2)} | x3=${_fmtHrs(sumX3)} | x4=${_fmtHrs(sumX4)}.',
                        style: const TextStyle(fontSize: 12.5, color: MmiColors.primaryDark),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          showCheckboxColumn: false,
                          headingRowColor: WidgetStateProperty.all(const Color(0xFFEFF6FF)),
                          columnSpacing: 16,
                          horizontalMargin: 14,
                          dataRowMinHeight: 40,
                          dataRowMaxHeight: 46,
                          columns: const [
                            DataColumn(label: Text('Tanggal', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Hari', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Masuk', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Keluar', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Normal', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('Lembur', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x1.5', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x2', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x3', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x4', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('OT Unit', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('Keterangan / Aksi', style: TextStyle(fontWeight: FontWeight.w700))),
                          ],
                          rows: pkg.days.map((d) {
                            final unresolvedFail = d.isFailedFinger && !d.isManuallyEdited;
                            Color? rowColor;
                            if (unresolvedFail) {
                              rowColor = const Color(0xFFFEF9C3);
                            } else if (d.status == DayStatus.off) {
                              rowColor = const Color(0xFFF8FAFC);
                            }
                            return DataRow(
                              color: rowColor != null ? WidgetStateProperty.all(rowColor) : null,
                              onSelectChanged: (_) => _editDay(d),
                              cells: [
                                DataCell(Text(TsPdfGenerator.fmtDateShort(d.date))),
                                DataCell(Text(TsPdfGenerator.dayNameIndo(d.date))),
                                DataCell(_statusBadge(d)),
                                DataCell(Text(d.displayIn ?? '-')),
                                DataCell(Text(d.displayOut ?? '-')),
                                DataCell(Text(_fmtHrs(d.ot.normalHours))),
                                DataCell(Text(_fmtHrs(d.ot.otHours))),
                                DataCell(Text(d.ot.x15 > 0 ? _fmtHrs(d.ot.x15) : '-')),
                                DataCell(Text(d.ot.x2 > 0 ? _fmtHrs(d.ot.x2) : '-')),
                                DataCell(Text(d.ot.x3 > 0 ? _fmtHrs(d.ot.x3) : '-')),
                                DataCell(Text(d.ot.x4 > 0 ? _fmtHrs(d.ot.x4) : '-')),
                                DataCell(Text(
                                  _fmtHrs(d.ot.otUnits),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                )),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (unresolvedFail)
                                        const Text(
                                          'Gagal Finger',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFB45309),
                                          ),
                                        )
                                      else if (d.isManuallyEdited)
                                        Text(
                                          d.note.isEmpty ? 'Revisi' : d.note,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF047857),
                                          ),
                                        ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        tooltip: 'Edit baris ini',
                                        icon: const Icon(Icons.edit_outlined, size: 17, color: MmiColors.primary),
                                        onPressed: () => _editDay(d),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _kpiBox(String label, String val, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MmiColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: MmiColors.textMuted)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: accent)),
        ],
      ),
    );
  }

  Widget _statusBadge(DayRecord d) {
    Color bg;
    Color fg;
    switch (d.status) {
      case DayStatus.off:
        bg = const Color(0xFF1F788C);
        fg = Colors.white;
        break;
      case DayStatus.lembur:
        bg = const Color(0xFFFDE047);
        fg = const Color(0xFF1A233A);
        break;
      case DayStatus.malam:
        bg = const Color(0xFFDBEAFE);
        fg = MmiColors.primaryDark;
        break;
      case DayStatus.cuti:
      case DayStatus.izin:
      case DayStatus.sakit:
        bg = const Color(0xFFFED7AA);
        fg = const Color(0xFF9A3412);
        break;
      case DayStatus.siang:
        bg = const Color(0xFFEFF6FF);
        fg = MmiColors.textDark;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        TsPdfGenerator.statusLabel(d, pkg.rosterType),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}).firstMatch(rawOut.trim());
      if (match == null) return;
      final h = int.tryParse(match.group(1)!);
      final min = int.tryParse(match.group(2)!);
      if (h == null || min == null || h > 23 || min > 59) return;
      final outMin = h * 60 + min;

      int baseEndMin;
      if (status == DayStatus.malam) {
        baseEndMin = 7 * 60;
      } else if (status == DayStatus.lembur || is63Init) {
        baseEndMin = 19 * 60;
      } else {
        baseEndMin = 17 * 60;
      }

      int diffMin = outMin - baseEndMin;
      if (status != DayStatus.malam && outMin < 6 * 60) {
        diffMin = (outMin + 24 * 60) - baseEndMin;
      }
      if (diffMin < 30) {
        extraJamCtrl.text = '0';
        extraMenitCtrl.text = '0';
        extraHours = 0.0;
        return;
      }
      final ej = (diffMin ~/ 60).clamp(0, 12);
      final em = diffMin % 60;
      extraJamCtrl.text = ej.toString();
      extraMenitCtrl.text = em.toString();
      extraHours = ej + (em / 60.0);
    }
    final is63Init = pkg.rosterType == RosterType.roster63;
    String defaultInFor(DayStatus st) {
      if (st == DayStatus.malam) return '19.00';
      if (st == DayStatus.siang || st == DayStatus.lembur) return '07.00';
      return '';
    }
    String defaultOutFor(DayStatus st) {
      if (st == DayStatus.malam) return '07.00';
      if (st == DayStatus.lembur) return '19.00';
      if (st == DayStatus.siang) return is63Init ? '19.00' : '17.00';
      return '';
    }
    final initIn = (day.displayIn != null && day.displayIn!.isNotEmpty)
        ? day.displayIn!
        : defaultInFor(status);
    final initOut = (day.displayOut != null && day.displayOut!.isNotEmpty)
        ? day.displayOut!
        : defaultOutFor(status);
    final inCtrl = TextEditingController(text: initIn);
    final outCtrl = TextEditingController(text: initOut);
    final noteCtrl = TextEditingController(text: day.note);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final is63 = pkg.rosterType == RosterType.roster63;
          final showBlock = is63 &&
              (status == DayStatus.siang || status == DayStatus.malam);
          final showWorkInputs = status == DayStatus.siang ||
              status == DayStatus.malam ||
              status == DayStatus.lembur;

          final previewOt = PayrollEngine.computeDayOt(
            status: status,
            rosterType: pkg.rosterType,
            dayInBlock: showBlock ? dayInBlock : 0,
            extraHours: extraHours,
          );

          return AlertDialog(
            title: Text(
              'Revisi ${TsPdfGenerator.fmtDateShort(day.date)} (${TsPdfGenerator.dayNameIndo(day.date)})',
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (day.isFailedFinger)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFF59E0B)),
                        ),
                        child: Text(
                          'Anomali Gagal Finger: In=${day.rawIn ?? "-"} | Out=${day.rawOut ?? "-"}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    DropdownButtonFormField<DayStatus>(
                      initialValue: status,
                      decoration: const InputDecoration(
                        labelText: 'Status Hari Kerja',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: DayStatus.siang, child: Text('SIANG (Kerja)')),
                        DropdownMenuItem(value: DayStatus.malam, child: Text('MALAM (Shift Malam)')),
                        DropdownMenuItem(value: DayStatus.lembur, child: Text('LEMBUR (Hari Libur / Off)')),
                        DropdownMenuItem(value: DayStatus.off, child: Text('OFF')),
                        DropdownMenuItem(value: DayStatus.cuti, child: Text('CUTI')),
                        DropdownMenuItem(value: DayStatus.izin, child: Text('IZIN')),
                        DropdownMenuItem(value: DayStatus.sakit, child: Text('SAKIT')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setLocal(() {
                            status = v;
                            if (v == DayStatus.siang || v == DayStatus.malam || v == DayStatus.lembur) {
                              inCtrl.text = defaultInFor(v);
                              outCtrl.text = defaultOutFor(v);
                              syncExtraFromOutClock(outCtrl.text);
                            } else {
                              inCtrl.text = '';
                              outCtrl.text = '';
                              extraJamCtrl.text = '0';
                              extraMenitCtrl.text = '0';
                              extraHours = 0.0;
                            }
                          });
                        }
                      },
                    ),
                    if (showBlock) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: dayInBlock,
                        decoration: const InputDecoration(
                          labelText: 'Hari ke- (Blok Roster 6:3)',
                          border: OutlineInputBorder(),
                        ),
                        items: List.generate(
                          6,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(i + 1 == 6 ? 'Hari ke-6 (13,5 unit)' : 'Hari ke-${i + 1}'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) setLocal(() => dayInBlock = v);
                        },
                      ),
                    ],
                    if (showWorkInputs) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: inCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jam Masuk (cth 07.00)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: outCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jam Keluar (cth 19.00)',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (v) => setLocal(() => syncExtraFromOutClock(v)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            is63
                                ? 'Tambahan Lembur (+Jam & +Menit)'
                                : (status == DayStatus.siang
                                    ? 'Lembur Lewat Jam 17 (+Jam & +Menit)'
                                    : 'Tambahan Lembur (+Jam & +Menit)'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: extraJamCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: '+Jam (cth 3)',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (_) => setLocal(syncExtraFromInputs),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: extraMenitCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: '+Menit (0-59)',
                                    hintText: 'cth 30 / 15 / 45',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (_) => setLocal(syncExtraFromInputs),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final p in const [
                                ('+0', 0, 0),
                                ('+30m', 0, 30),
                                ('+1j', 1, 0),
                                ('+1j 30m', 1, 30),
                                ('+2j', 2, 0),
                                ('+3j 30m', 3, 30),
                              ])
                                ActionChip(
                                  label: Text(p.$1, style: const TextStyle(fontSize: 11.5)),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    setLocal(() {
                                      extraJamCtrl.text = p.$2.toString();
                                      extraMenitCtrl.text = p.$3.toString();
                                      syncExtraFromInputs();
                                    });
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Catatan Revisi (opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: MmiColors.primarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Preview Hitungan: Kerja ${_fmtHrs(previewOt.workHours)}j \u2022 Normal ${_fmtHrs(previewOt.normalHours)}j \u2022 Lembur ${_fmtHrs(previewOt.otHours)}j \u2022 OT = ${_fmtHrs(previewOt.otUnits)} unit',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: MmiColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan Revisi'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      setState(() {
        day.status = status;
        day.dayInBlock = (pkg.rosterType == RosterType.roster63 &&
                (status == DayStatus.siang || status == DayStatus.malam))
            ? dayInBlock
            : 0;
        day.extraHours = extraHours;
        day.editedIn = inCtrl.text.trim().isEmpty ? null : inCtrl.text.trim();
        day.editedOut = outCtrl.text.trim().isEmpty ? null : outCtrl.text.trim();
        day.note = noteCtrl.text.trim();
        day.isManuallyEdited = true;
        day.ot = PayrollEngine.computeDayOt(
          status: day.status,
          rosterType: pkg.rosterType,
          dayInBlock: day.dayInBlock,
          extraHours: day.extraHours,
        );
      });
      SessionStore.instance.saveCurrent();
    }
  }

    String _fmtHrs(double v) {
    if ((v - v.roundToDouble()).abs() < 0.005) return v.round().toString();
    final s = v.toStringAsFixed(2);
    if (s.endsWith('0')) return s.substring(0, s.length - 1);
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final basicEff = math.max(0, pkg.basicSalary - pkg.prorataDeduction);
    final hourly = (basicEff / 173.0).round();
    final is63 = pkg.rosterType == RosterType.roster63;

    double sumX15 = 0, sumX2 = 0, sumX3 = 0, sumX4 = 0;
    for (final d in pkg.days) {
      sumX15 += d.ot.x15;
      sumX2 += d.ot.x2;
      sumX3 += d.ot.x3;
      sumX4 += d.ot.x4;
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: MmiColors.primaryDark,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Produk 1 (TS) \u2022 ${pkg.fullName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              'ID ${pkg.userId} \u2022 ${is63 ? "6:3 Lapangan" : "5:2 Kantor"} \u2022 Gapok ${_fmtRp(pkg.basicSalary)}',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFD6E8FF)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Lanjut Produk 2 (Slip Final)',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SlipFinalScreen(package: pkg))),
            icon: const Icon(Icons.receipt_long_rounded),
          ),
          IconButton(
            tooltip: 'Reset semua revisi manual',
            onPressed: _resetAllEdits,
            icon: const Icon(Icons.restore_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: MmiColors.primaryDark,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              onPressed: _exporting ? null : _downloadTsPdf,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text(
                'Download PDF TS',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 12, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // KPI Summary Bar
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _kpiBox('Kehadiran', '${pkg.totalWorkDays} Hari', MmiColors.primary),
                        _kpiBox('Jam Lembur', '${pkg.totalOtHours.toStringAsFixed(1)} Jam', MmiColors.primaryDark),
                        _kpiBox('Total Unit OT', '${pkg.totalOtUnits.toStringAsFixed(1)} Unit', MmiColors.accent),
                        _kpiBox('Tarif / Jam', _fmtRp(hourly), MmiColors.textDark),
                        _kpiBox('Total Lembur', _fmtRp(pkg.estimatedOvertimePay), const Color(0xFF047857)),
                        ActionChip(
                          avatar: const Icon(Icons.swap_horiz_rounded, size: 16, color: MmiColors.primaryDark),
                          label: Text(
                            is63 ? 'Roster: 6:3 Lapangan' : 'Roster: 5:2 Kantor',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: MmiColors.primaryDark),
                          ),
                          backgroundColor: MmiColors.primarySoft,
                          onPressed: _toggleRoster,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: MmiColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: MmiColors.border),
                      ),
                      child: Text(
                        'Klik baris tanggal mana saja untuk revisi (Gagal Finger, Lembur, Cuti, Izin, Sakit, atau +Jam). Rincian pengali: x1,5=${_fmtHrs(sumX15)} | x2=${_fmtHrs(sumX2)} | x3=${_fmtHrs(sumX3)} | x4=${_fmtHrs(sumX4)}.',
                        style: const TextStyle(fontSize: 12.5, color: MmiColors.primaryDark),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          showCheckboxColumn: false,
                          headingRowColor: WidgetStateProperty.all(const Color(0xFFEFF6FF)),
                          columnSpacing: 16,
                          horizontalMargin: 14,
                          dataRowMinHeight: 40,
                          dataRowMaxHeight: 46,
                          columns: const [
                            DataColumn(label: Text('Tanggal', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Hari', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Masuk', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Keluar', style: TextStyle(fontWeight: FontWeight.w700))),
                            DataColumn(label: Text('Normal', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('Lembur', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x1.5', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x2', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x3', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('x4', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('OT Unit', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                            DataColumn(label: Text('Keterangan / Aksi', style: TextStyle(fontWeight: FontWeight.w700))),
                          ],
                          rows: pkg.days.map((d) {
                            final unresolvedFail = d.isFailedFinger && !d.isManuallyEdited;
                            Color? rowColor;
                            if (unresolvedFail) {
                              rowColor = const Color(0xFFFEF9C3);
                            } else if (d.status == DayStatus.off) {
                              rowColor = const Color(0xFFF8FAFC);
                            }
                            return DataRow(
                              color: rowColor != null ? WidgetStateProperty.all(rowColor) : null,
                              onSelectChanged: (_) => _editDay(d),
                              cells: [
                                DataCell(Text(TsPdfGenerator.fmtDateShort(d.date))),
                                DataCell(Text(TsPdfGenerator.dayNameIndo(d.date))),
                                DataCell(_statusBadge(d)),
                                DataCell(Text(d.displayIn ?? '-')),
                                DataCell(Text(d.displayOut ?? '-')),
                                DataCell(Text(_fmtHrs(d.ot.normalHours))),
                                DataCell(Text(_fmtHrs(d.ot.otHours))),
                                DataCell(Text(d.ot.x15 > 0 ? _fmtHrs(d.ot.x15) : '-')),
                                DataCell(Text(d.ot.x2 > 0 ? _fmtHrs(d.ot.x2) : '-')),
                                DataCell(Text(d.ot.x3 > 0 ? _fmtHrs(d.ot.x3) : '-')),
                                DataCell(Text(d.ot.x4 > 0 ? _fmtHrs(d.ot.x4) : '-')),
                                DataCell(Text(
                                  _fmtHrs(d.ot.otUnits),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                )),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (unresolvedFail)
                                        const Text(
                                          'Gagal Finger',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFB45309),
                                          ),
                                        )
                                      else if (d.isManuallyEdited)
                                        Text(
                                          d.note.isEmpty ? 'Revisi' : d.note,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF047857),
                                          ),
                                        ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        tooltip: 'Edit baris ini',
                                        icon: const Icon(Icons.edit_outlined, size: 17, color: MmiColors.primary),
                                        onPressed: () => _editDay(d),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _kpiBox(String label, String val, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MmiColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: MmiColors.textMuted)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: accent)),
        ],
      ),
    );
  }

  Widget _statusBadge(DayRecord d) {
    Color bg;
    Color fg;
    switch (d.status) {
      case DayStatus.off:
        bg = const Color(0xFF1F788C);
        fg = Colors.white;
        break;
      case DayStatus.lembur:
        bg = const Color(0xFFFDE047);
        fg = const Color(0xFF1A233A);
        break;
      case DayStatus.malam:
        bg = const Color(0xFFDBEAFE);
        fg = MmiColors.primaryDark;
        break;
      case DayStatus.cuti:
      case DayStatus.izin:
      case DayStatus.sakit:
        bg = const Color(0xFFFED7AA);
        fg = const Color(0xFF9A3412);
        break;
      case DayStatus.siang:
        bg = const Color(0xFFEFF6FF);
        fg = MmiColors.textDark;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        TsPdfGenerator.statusLabel(d, pkg.rosterType),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}