import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../engine/finger_parser.dart';
import '../engine/master_store.dart';
import '../engine/payroll_engine.dart';
import '../engine/session_store.dart';
import '../engine/wa_helper.dart';
import '../pdf/slip_pdf_generator.dart';
import '../theme/mmi_theme.dart';

class SlipFinalScreen extends StatefulWidget {
  final EmployeePackage package;

  const SlipFinalScreen({super.key, required this.package});

  @override
  State<SlipFinalScreen> createState() => _SlipFinalScreenState();
}

class _SlipFinalScreenState extends State<SlipFinalScreen> {
  static const List<String> _ptkpOptions = [
    'TK0', 'TK1', 'TK2', 'TK3',
    'K0', 'K1', 'K2', 'K3',
    'M0', 'M1', 'M2', 'M3',
    'S0', 'S1', 'S2', 'S3',
  ];

  late final TextEditingController _salaryCtrl;
  late final TextEditingController _prorataCtrl;
  late final TextEditingController _posCtrl;
  late final TextEditingController _levelCtrl;
  late final TextEditingController _locCtrl;
  late final TextEditingController _contractCtrl;
  late final TextEditingController _npwpCtrl;
  late final TextEditingController _bankCtrl;
  late final TextEditingController _accCtrl;
  late final TextEditingController _pphOverrideCtrl;
  bool _usePphOverride = false;

  bool _exporting = false;

  EmployeePackage get pkg => widget.package;

  @override
  void initState() {
    super.initState();
    _salaryCtrl = TextEditingController(text: pkg.basicSalary.toString());
    _prorataCtrl = TextEditingController(text: pkg.prorataDeduction.toString());
    _posCtrl = TextEditingController(text: pkg.position);
    _levelCtrl = TextEditingController(text: pkg.level);
    _locCtrl = TextEditingController(text: pkg.location);
    _contractCtrl = TextEditingController(text: pkg.contractNo);
    _npwpCtrl = TextEditingController(text: pkg.npwp);
    _bankCtrl = TextEditingController(text: pkg.bankName);
    _accCtrl = TextEditingController(text: pkg.bankAccount);
    _usePphOverride = pkg.pph21Override != null;
    _pphOverrideCtrl = TextEditingController(text: pkg.pph21Override?.toString() ?? '');
  }

  @override
  void dispose() {
    _salaryCtrl.dispose();
    _prorataCtrl.dispose();
    _posCtrl.dispose();
    _levelCtrl.dispose();
    _locCtrl.dispose();
    _contractCtrl.dispose();
    _npwpCtrl.dispose();
    _bankCtrl.dispose();
    _accCtrl.dispose();
    _pphOverrideCtrl.dispose();
    super.dispose();
  }

  int _parseInt(String s) =>
      int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  int _parseSignedInt(String s) {
    final trimmed = s.trim();
    final isNeg = trimmed.startsWith('-');
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    final val = int.tryParse(digits) ?? 0;
    return isNeg ? -val : val;
  }

  void _syncFieldsToPkg() {
    pkg.basicSalary = _parseInt(_salaryCtrl.text);
    pkg.prorataDeduction = _parseInt(_prorataCtrl.text);
    pkg.position = _posCtrl.text.trim();
    pkg.level = _levelCtrl.text.trim();
    pkg.location = _locCtrl.text.trim();
    pkg.contractNo = _contractCtrl.text.trim();
    pkg.npwp = _npwpCtrl.text.trim();
    pkg.bankName = _bankCtrl.text.trim();
    pkg.bankAccount = _accCtrl.text.trim();
    pkg.pph21Override = _usePphOverride ? _parseSignedInt(_pphOverrideCtrl.text) : null;
    SessionStore.instance.saveCurrent();
  }

  SlipCalculation _computeSlip() {
    return PayrollEngine.calculateSlip(
      workDays: pkg.totalWorkDays,
      otUnits: pkg.totalOtUnits,
      basicFull: pkg.basicSalary,
      prorataDeduction: pkg.prorataDeduction,
      maritalStatus: pkg.maritalStatus,
      bpjsKesExtraDeps: pkg.bpjsKesExtraDeps,
      extras: pkg.extras,
      pph21Override: pkg.pph21Override,
    );
  }

  String _fmtRp(int v, {bool neg = false}) {
    if (v == 0) return 'Rp -';
    final s = v.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rev = s.length - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1) buf.write('.');
    }
    if (neg || v < 0) return 'Rp ($buf)';
    return 'Rp $buf';
  }

  String _catLabel(SlipExtraCategory c) {
    switch (c) {
      case SlipExtraCategory.tunjTetap:
        return 'Tunjangan Tetap';
      case SlipExtraCategory.tunjTidakTetap:
        return 'Tunjangan Tidak Tetap';
      case SlipExtraCategory.thrk:
        return 'THRK';
      case SlipExtraCategory.rapelOt:
        return 'Rapel Over Time';
      case SlipExtraCategory.kompensasiPkwt:
        return 'Kompensasi PKWT';
      case SlipExtraCategory.koreksi:
        return 'Koreksi (+/-)';
      case SlipExtraCategory.bonus:
        return 'Bonus';
      case SlipExtraCategory.potonganPinjaman:
        return 'Potongan Pinjaman';
      case SlipExtraCategory.potonganThrDibayar:
        return 'Correction THR Dibayarkan';
    }
  }

  Future<void> _saveToMaster() async {
    _syncFieldsToPkg();
    await MasterStore.instance.saveFromPackage(pkg);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Profil "${pkg.fullName}" disimpan ke Master Karyawan.'),
          backgroundColor: MmiColors.primaryDark,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _addExtraItem() async {
    SlipExtraCategory cat = SlipExtraCategory.bonus;
    bool isPercent = false;
    final labelCtrl = TextEditingController(text: 'Bonus Q2');
    final valCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: const Text(
              'Tambah Item Slip (9 Kategori)',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<SlipExtraCategory>(
                    initialValue: cat,
                    decoration: const InputDecoration(
                      labelText: 'Kategori Slip',
                      border: OutlineInputBorder(),
                    ),
                    items: SlipExtraCategory.values
                        .map((c) => DropdownMenuItem(value: c, child: Text(_catLabel(c))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setLocal(() {
                          cat = v;
                          labelCtrl.text = _catLabel(v);
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Label Baris (cth: Bonus Q2)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Nominal (Rp)')),
                      ButtonSegment(value: true, label: Text('Persentase (% Gapok)')),
                    ],
                    selected: {isPercent},
                    onSelectionChanged: (s) => setLocal(() => isPercent = s.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: isPercent
                          ? 'Persentase dari Gapok (cth: 137.80)'
                          : 'Nominal Rupiah (cth: 500000)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tambahkan'),
              ),
            ],
          );
        },
      ),
    );

    if (ok == true) {
      final raw = valCtrl.text.trim().replaceAll(',', '.');
      if (isPercent) {
        final pct = double.tryParse(raw) ?? 0.0;
        if (pct > 0) {
          setState(() {
            pkg.extras.add(
              SlipExtraItem(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                category: cat,
                label: labelCtrl.text.trim(),
                percentOfBasic: pct,
              ),
            );
          });
        }
      } else {
        final amt = int.tryParse(valCtrl.text.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;
        if (amt != 0) {
          setState(() {
            pkg.extras.add(
              SlipExtraItem(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                category: cat,
                label: labelCtrl.text.trim(),
                amount: amt,
              ),
            );
          });
        }
      }
    }
  }

  Future<void> _downloadFinalPdf() async {
    _syncFieldsToPkg();
    setState(() => _exporting = true);
    try {
      final calc = _computeSlip();
      final bytes = await SlipPdfGenerator.generateFinalPacketPdf(pkg, calc);
      final safeName = pkg.fullName.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Slip_$safeName.pdf',
      );
      await SessionStore.instance.recordExport(empName: pkg.fullName, empId: pkg.userId, productType: 'Produk 2 (Slip Final + TS)', fileName: 'Slip_$safeName.pdf');
      if (mounted) _showSendWaDialog();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal export PDF Slip Final: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showSendWaDialog() async {
    final master = MasterStore.instance.findByName(pkg.fullName);
    final rawPhone = master?.whatsappNumber ?? '';
    final normalized = WaHelper.normalizePhone(rawPhone);
    final msgCtrl = TextEditingController(text: WaHelper.slipTemplate);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kirim Slip Gaji ke WhatsApp?'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                normalized.isNotEmpty
                    ? 'Tujuan: ${pkg.fullName} (+$normalized)'
                    : 'Tujuan: ${pkg.fullName} (Nomor WA belum diisi di Master \u2014 pilih kontak manual di WA)',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'PDF sudah terunduh. Klik Buka WhatsApp lalu lampirkan file PDF-nya di chat.',
                style: TextStyle(fontSize: 12, color: MmiColors.textMuted),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: msgCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Pesan WhatsApp',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () {
              WaHelper.openWhatsApp(rawPhone: rawPhone, message: msgCtrl.text);
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.chat_rounded, size: 17),
            label: const Text('Buka WhatsApp'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calc = _computeSlip();
    final safePtkp = _ptkpOptions.contains(pkg.maritalStatus) ? pkg.maritalStatus : 'M0';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: MmiColors.primaryDark,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Produk 2 (Slip Final + TS) \u2022 ${pkg.fullName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              'Hadir ${calc.workDays} hari \u2022 OT ${calc.otUnits.toStringAsFixed(1)} unit \u2022 TER ${calc.pphCategory} (${calc.pphRatePercent.toStringAsFixed(2)}%)',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFD6E8FF)),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: MmiColors.primaryDark,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              onPressed: _exporting ? null : _downloadFinalPdf,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text(
                'Download PDF (2 Hal)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Kirim WA ke Karyawan',
            onPressed: _showSendWaDialog,
            icon: const Icon(Icons.chat_rounded),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final leftForm = _buildFormPanel(safePtkp, calc);
          final rightPreview = _buildPreviewPanel(calc);

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 14, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1220),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: leftForm),
                          const SizedBox(width: 18),
                          Expanded(flex: 5, child: rightPreview),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          rightPreview,
                          const SizedBox(height: 16),
                          leftForm,
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFormPanel(String safePtkp, SlipCalculation calc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Komponen Gaji & Profil Slip',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: MmiColors.textDark,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _saveToMaster,
                      icon: const Icon(Icons.save_outlined, size: 17),
                      label: const Text('Simpan ke Master'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _salaryCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Gaji Pokok (Rp)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(_syncFieldsToPkg),
                      ),
                    ),
                    const SizedBox(width: 10),
                                        Expanded(
                      child: TextField(
                        controller: _prorataCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Potongan Prorata (Rp)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(_syncFieldsToPkg),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _usePphOverride
                        ? const Color(0xFFFFF8E1)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _usePphOverride
                          ? const Color(0xFFFFB300)
                          : const Color(0xFFDCE6F5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Revisi Manual PPh 21 (Penyesuaian Desember)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0D47A1),
                          ),
                        ),
                        subtitle: Text(
                          'Otomatis TER ${calc.pphCategory} (${calc.pphRatePercent.toStringAsFixed(2)}%): ${_fmtRp(calc.pph21Auto)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        value: _usePphOverride,
                        onChanged: (val) {
                          setState(() {
                            _usePphOverride = val;
                            if (val && _pphOverrideCtrl.text.trim().isEmpty) {
                              _pphOverrideCtrl.text = calc.pph21Auto.toString();
                            }
                            _syncFieldsToPkg();
                          });
                        },
                      ),
                      if (_usePphOverride) ...[
                        const SizedBox(height: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _pphOverrideCtrl,
                              keyboardType: const TextInputType.numberWithOptions(signed: true),
                              decoration: const InputDecoration(
                                labelText: 'Nominal PPh 21 Revisi (Rp)',
                                hintText: 'cth 250000, 0, atau -150000',
                                helperText: 'Positif = potong/kurang bayar, 0 = nihil, negatif (-) = lebih bayar',
                                isDense: true,
                                border: OutlineInputBorder(),
                                fillColor: Colors.white,
                                filled: true,
                              ),
                              onChanged: (_) => setState(_syncFieldsToPkg),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _pphOverrideCtrl.text = calc.pph21Auto.toString();
                                      _syncFieldsToPkg();
                                    });
                                  },
                                  child: const Text('Ikut TER'),
                                ),
                                OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _pphOverrideCtrl.text = '0';
                                      _syncFieldsToPkg();
                                    });
                                  },
                                  child: const Text('Nol (0)'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: safePtkp,
                        decoration: InputDecoration(
                          labelText: 'PTKP (TER ${calc.pphCategory})',
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        items: _ptkpOptions
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => pkg.maritalStatus = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: pkg.bpjsKesExtraDeps.clamp(0, 10),
                        decoration: const InputDecoration(
                          labelText: 'Tambahan BPJS Kes',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: List.generate(
                          11,
                          (i) => DropdownMenuItem(value: i, child: Text('$i org (+$i%)')),
                        ),
                        onChanged: (v) {
                          if (v != null) setState(() => pkg.bpjsKesExtraDeps = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _contractCtrl,
                        decoration: const InputDecoration(
                          labelText: 'No. Kontrak / ID',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => _syncFieldsToPkg(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _locCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Lokasi Kerja',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => _syncFieldsToPkg(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _posCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Jabatan',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => _syncFieldsToPkg(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _levelCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Kategori / Level',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => _syncFieldsToPkg(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bankCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nama Bank',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => _syncFieldsToPkg(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _accCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nomor Rekening',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => _syncFieldsToPkg(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _npwpCtrl,
                  decoration: const InputDecoration(
                    labelText: 'NPWP',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => _syncFieldsToPkg(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Item Tambahan / Potongan (9 Kategori)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: MmiColors.textDark,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _addExtraItem,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Tambah Item'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (pkg.extras.isEmpty)
                  const Text(
                    'Belum ada item tambahan (misal Bonus Q2 %, THRK, Rapel OT, Potongan Pinjaman).',
                    style: TextStyle(fontSize: 12.5, color: MmiColors.textMuted),
                  )
                else
                  ...pkg.extras.map((item) {
                    final resolved = item.percentOfBasic > 0
                        ? (calc.basicEffective * (item.percentOfBasic / 100.0)).round()
                        : item.amount;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item.label,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                      subtitle: Text(
                        item.percentOfBasic > 0
                            ? '${_catLabel(item.category)} \u2022 ${item.percentOfBasic.toStringAsFixed(2)}% = ${_fmtRp(resolved)}'
                            : '${_catLabel(item.category)} \u2022 ${_fmtRp(resolved)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFC62828), size: 19),
                        onPressed: () => setState(() => pkg.extras.removeWhere((e) => e.id == item.id)),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewPanel(SlipCalculation calc) {
    Widget line(String label, String val, {bool bold = false, Color? color}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: color ?? MmiColors.textDark,
                ),
              ),
            ),
            Text(
              val,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                color: color ?? MmiColors.textDark,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [MmiColors.primaryDark, MmiColors.primary],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL PENGHASILAN BERSIH (TAKE HOME PAY)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD6E8FF),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _fmtRp(calc.totalBersih),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            line('2. Gaji Pokok Efektif', _fmtRp(calc.basicEffective)),
            line('   Tunjangan Tetap', _fmtRp(calc.tunjTetap)),
            line('   Jamsostek Perusahaan (7,74% / label 5,74%)', _fmtRp(calc.jamsostekPerusahaan)),
            line('   Jumlah Bagian 2', _fmtRp(calc.jumlahBagian2), bold: true),
            const Divider(height: 14),
            line('3. Upah Lembur (${calc.otUnits.toStringAsFixed(1)} unit)', _fmtRp(calc.upahLembur)),
            line('   Tunjangan Tidak Tetap', _fmtRp(calc.tunjTidakTetap)),
            line('4. TOTAL PENGHASILAN KOTOR', _fmtRp(calc.totalKotor), bold: true, color: MmiColors.primaryDark),
            const Divider(height: 14),
            line('5. Tidak Tetap / Lainnya (${calc.bonusDisplayLabel})', _fmtRp(calc.jumlahBagian5), bold: true, color: MmiColors.primary),
            const Divider(height: 14),
            line(
              calc.isPph21Overridden
                  ? '6. PPh 21 (Revisi Manual / Penyesuaian Desember)'
                  : '6. PPh 21 (TER ${calc.pphCategory} ${calc.pphRatePercent.toStringAsFixed(2)}% dari Bruto ${_fmtRp(calc.brutoPajak)})',
              calc.pph21 < 0 ? '+${_fmtRp(calc.pph21.abs())}' : _fmtRp(calc.pph21, neg: true),
              color: calc.pph21 < 0 ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
            ),
            line('   Potongan Pinjaman', _fmtRp(calc.potonganPinjaman, neg: true)),
            line('   Iuran Jamsostek Karyawan (3% / label 2%)', _fmtRp(calc.iuranJamsostekKaryawan, neg: true)),
            line('   Iuran BPJS Kes Karyawan (${1 + pkg.bpjsKesExtraDeps}%)', _fmtRp(calc.iuranBpjsKesKaryawan, neg: true)),
            line('   Correction Jamsostek Perusahaan', _fmtRp(calc.jamsostekPerusahaan, neg: true)),
            line('   Correction THR Dibayarkan', _fmtRp(calc.potonganThrDibayar, neg: true)),
            line(
              calc.totalPotongan < 0
                  ? '   Total Pengembalian (Lebih Bayar)'
                  : '   Total Potongan',
              calc.totalPotongan < 0
                  ? '+${_fmtRp(calc.totalPotongan.abs())}'
                  : _fmtRp(calc.totalPotongan, neg: true),
              bold: true,
              color: calc.totalPotongan < 0
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFFC62828),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _exporting ? null : _downloadFinalPdf,
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('Download PDF Produk 2 (Slip Gaji + TS)'),
            ),
          ],
        ),
      ),
    );
  }
}