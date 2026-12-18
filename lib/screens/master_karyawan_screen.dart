import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import '../engine/wa_helper.dart';
import 'package:flutter/material.dart';
import '../engine/master_store.dart';
import '../engine/payroll_engine.dart';
import '../theme/mmi_theme.dart';

enum _MasterFilter { all, roster63, roster52 }

class MasterKaryawanScreen extends StatefulWidget {
  const MasterKaryawanScreen({super.key});

  @override
  State<MasterKaryawanScreen> createState() => _MasterKaryawanScreenState();
}

class _MasterKaryawanScreenState extends State<MasterKaryawanScreen> {
  String _search = '';
  _MasterFilter _filter = _MasterFilter.all;

  static const List<String> _ptkpOptions = [
    'TK0', 'TK1', 'TK2', 'TK3',
    'K0', 'K1', 'K2', 'K3',
    'M0', 'M1', 'M2', 'M3',
    'S0', 'S1', 'S2', 'S3',
  ];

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

  Future<void> _openEditor({MasterEmployee? existing}) async {
    final isNew = existing == null;
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final idCtrl = TextEditingController(text: existing?.userId ?? '');
    final contractCtrl = TextEditingController(text: existing?.contractNo ?? '');
    final deptCtrl = TextEditingController(text: existing?.department ?? 'SMG');
    final posCtrl = TextEditingController(text: existing?.position ?? '');
    final levelCtrl = TextEditingController(text: existing?.level ?? 'Non Staff');
    final locCtrl = TextEditingController(text: existing?.location ?? 'Kintap');
    final salaryCtrl = TextEditingController(
      text: (existing?.basicSalary ?? 3843100).toString(),
    );
    final npwpCtrl = TextEditingController(text: existing?.npwp ?? '0,00');
    final bankCtrl = TextEditingController(text: existing?.bankName ?? 'BNI');
    final accCtrl = TextEditingController(text: existing?.bankAccount ?? '');
    final waCtrl = TextEditingController(text: existing?.whatsappNumber ?? '');

    RosterType roster = existing?.rosterType ?? RosterType.roster63;
    String marital = _ptkpOptions.contains(existing?.maritalStatus)
        ? existing!.maritalStatus
        : 'M0';
    int extraDeps = existing?.bpjsKesExtraDeps ?? 0;
    DateTime? anchorDate = existing?.rosterAnchorDate;

    String fmtDayShort(int wd) {
      const names = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
      return names[(wd - 1).clamp(0, 6)];
    }

    String fmtAnchorInfo(RosterType rt, DateTime? dt) {
      if (dt == null) return 'Belum dikalibrasi (otomatis dari Excel)';
      final dStr = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      if (rt == RosterType.roster63) {
        return 'Siang Hari ke-1: ${fmtDayShort(dt.weekday)}, $dStr (Siklus 18 hari)';
      }
      final w1 = dt.weekday;
      final w5 = ((w1 + 3) % 7) + 1;
      final off1 = ((w1 + 4) % 7) + 1;
      final off2 = ((w1 + 5) % 7) + 1;
      return 'Kerja: ${fmtDayShort(w1)}-${fmtDayShort(w5)} \u2022 Off/Lembur: ${fmtDayShort(off1)} & ${fmtDayShort(off2)}';
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final autoTer = PayrollEngine.resolveAutoTerCategory(marital);
          return AlertDialog(
            title: Text(
              isNew ? 'Tambah Master Karyawan' : 'Edit Master: ${existing.fullName}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: MmiColors.textDark,
              ),
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      readOnly: !isNew,
                      decoration: InputDecoration(
                        labelText: 'Nama Lengkap Karyawan',
                        helperText: isNew
                            ? 'Samakan dengan nama di file finger agar cocok otomatis'
                            : 'Nama menjadi kunci pencocokan data finger',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: idCtrl,
                            decoration: const InputDecoration(
                              labelText: 'User ID Finger',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: contractCtrl,
                            decoration: const InputDecoration(
                              labelText: 'No. Kontrak / ID Karyawan',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tipe Roster (Terkunci di Data Master)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: MmiColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SegmentedButton<RosterType>(
                      segments: const [
                        ButtonSegment(
                          value: RosterType.roster63,
                          label: Text('6:3 Lapangan'),
                          icon: Icon(Icons.engineering_outlined, size: 17),
                        ),
                        ButtonSegment(
                          value: RosterType.roster52,
                          label: Text('5:2 Kantor'),
                          icon: Icon(Icons.business_center_outlined, size: 17),
                        ),
                      ],
                      selected: {roster},
                      onSelectionChanged: (s) => setLocal(() => roster = s.first),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF111111), width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            roster == RosterType.roster63
                                ? 'Kalibrasi Siang Hari ke-1 (Siklus 18 Hari)'
                                : 'Kalibrasi Hari Kerja ke-1 (5 Kerja + 2 Off)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: MmiColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            fmtAnchorInfo(roster, anchorDate),
                            style: const TextStyle(fontSize: 11.5, color: MmiColors.textMuted),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: ctx,
                                    initialDate: anchorDate ?? DateTime.now(),
                                    firstDate: DateTime(2024, 1, 1),
                                    lastDate: DateTime(2030, 12, 31),
                                  );
                                  if (picked != null) {
                                    setLocal(() => anchorDate = picked);
                                  }
                                },
                                icon: const Icon(Icons.calendar_today, size: 15),
                                label: Text(anchorDate == null ? 'Pilih Tanggal' : 'Ubah Tanggal'),
                              ),
                              if (anchorDate != null)
                                TextButton(
                                  onPressed: () => setLocal(() => anchorDate = null),
                                  child: const Text('Reset (Auto)'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: waCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor WhatsApp (cth: 081234567890)',
                        prefixIcon: Icon(Icons.chat_outlined, size: 18),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: salaryCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Gaji Pokok (Rp)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: marital,
                            decoration: InputDecoration(
                              labelText: 'Status PTKP (Auto TER $autoTer)',
                              border: const OutlineInputBorder(),
                            ),
                            items: _ptkpOptions
                                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setLocal(() => marital = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: extraDeps,
                            decoration: const InputDecoration(
                              labelText: 'Tanggungan Tambahan BPJS Kes',
                              border: OutlineInputBorder(),
                            ),
                            items: List.generate(
                              11,
                              (i) => DropdownMenuItem(
                                value: i,
                                child: Text('$i orang (+${i * 1}%)'),
                              ),
                            ),
                            onChanged: (v) {
                              if (v != null) setLocal(() => extraDeps = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: deptCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Departemen',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: posCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Jabatan / Posisi',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: levelCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Kategori / Level',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: locCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Lokasi Kerja',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: npwpCtrl,
                            decoration: const InputDecoration(
                              labelText: 'NPWP',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: bankCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nama Bank',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: accCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nomor Rekening',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx, true);
                },
                child: const Text('Simpan ke Master'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      final cleanName = nameCtrl.text.trim();
      final parsedSal = int.tryParse(
            salaryCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
          ) ??
          3843100;
      final emp = MasterEmployee(
        key: existing?.key ?? MasterEmployee.makeKey(cleanName),
        userId: idCtrl.text.trim(),
        fullName: cleanName,
        department: deptCtrl.text.trim(),
        rosterType: roster,
        rosterAnchorDate: anchorDate,
        weeklyOffDays: (roster == RosterType.roster52 && anchorDate != null)
            ? MasterEmployee.offDaysFromStartWeekday(anchorDate!.weekday)
            : (existing?.weeklyOffDays ?? {DateTime.saturday, DateTime.sunday}),
        basicSalary: parsedSal,
        maritalStatus: marital,
        bpjsKesExtraDeps: extraDeps,
        position: posCtrl.text.trim(),
        level: levelCtrl.text.trim(),
        location: locCtrl.text.trim(),
        npwp: npwpCtrl.text.trim(),
        bankName: bankCtrl.text.trim(),
        bankAccount: accCtrl.text.trim(),
        contractNo: contractCtrl.text.trim(),
        whatsappNumber: waCtrl.text.trim(),
      );
      await MasterStore.instance.upsert(emp);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Data Master "${emp.fullName}" berhasil disimpan.'),
            backgroundColor: MmiColors.primaryDark,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(MasterEmployee emp) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus dari Master Karyawan?'),
        content: Text(
          'Data master "${emp.fullName}" akan dihapus dari penyimpanan lokal browser ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await MasterStore.instance.deleteByKey(emp.key);
    }
  }

  void _exportMasterJson() {
    final store = MasterStore.instance;
    if (store.totalCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data Master Karyawan untuk di-backup.')),
      );
      return;
    }
    final now = DateTime.now();
    final dateTag =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final fileName = 'Master_Karyawan_Syam_$dateTag.json';
    WaHelper.downloadJsonFile(fileName, store.exportToJsonString());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Backup ${store.totalCount} karyawan diunduh ($fileName).')),
    );
  }

  Future<void> _importMasterJson() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final raw = utf8.decode(bytes);
      final res = await MasterStore.instance.importFromJsonString(raw);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Import Master selesai: ${res.added} baru ditambahkan, ${res.updated} diperbarui.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal import JSON: $e')),
      );
    }
  }

  Widget _masterActionButtons() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _exportMasterJson,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Export JSON'),
        ),
        OutlinedButton.icon(
          onPressed: _importMasterJson,
          icon: const Icon(Icons.upload_file_rounded, size: 18),
          label: const Text('Import JSON'),
        ),
        FilledButton.icon(
          onPressed: () => _openEditor(),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
          label: const Text('Tambah Karyawan'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MasterStore.instance,
      builder: (context, _) {
        final store = MasterStore.instance;
        final filtered = store.employees.where((e) {
          if (_search.isNotEmpty) {
            final q = _search.toLowerCase();
            final ok = e.fullName.toLowerCase().contains(q) ||
                e.userId.toLowerCase().contains(q) ||
                e.department.toLowerCase().contains(q);
            if (!ok) return false;
          }
          switch (_filter) {
            case _MasterFilter.all:
              return true;
            case _MasterFilter.roster63:
              return e.rosterType == RosterType.roster63;
            case _MasterFilter.roster52:
              return e.rosterType == RosterType.roster52;
          }
        }).toList();

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 760;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 28 : 16,
                vertical: 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: isWide
                              ? Row(
                                  children: [
                                    Expanded(child: _bannerText(store)),
                                    const SizedBox(width: 16),
                                    _masterActionButtons(),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _bannerText(store),
                                    const SizedBox(height: 14),
                                    _masterActionButtons(),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildFilterRow(store, isWide),
                      const SizedBox(height: 12),
                      if (filtered.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.badge_outlined,
                                  size: 44,
                                  color: MmiColors.primary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  store.totalCount == 0
                                      ? 'Belum Ada Data Master Karyawan'
                                      : 'Tidak ada karyawan cocok dengan pencarian.',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: MmiColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Import file finger di Menu Rekap Finger agar semua karyawan otomatis terekam di sini, atau klik "Tambah Karyawan".',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: MmiColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...filtered.map((emp) => _buildRowCard(emp, isWide)),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _bannerText(MasterStore store) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: MmiColors.primarySoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'DATA KARYAWAN',
            style: const TextStyle(
              color: MmiColors.primaryDark,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Master Karyawan',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: MmiColors.textDark,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Kelola roster, gaji pokok, PTKP, dan data rekening karyawan.',
          style: TextStyle(fontSize: 13, color: MmiColors.textMuted, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildFilterRow(MasterStore store, bool isWide) {
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _chip('Semua (${store.totalCount})', _MasterFilter.all),
        _chip('6:3 Lapangan (${store.count63})', _MasterFilter.roster63),
        _chip('5:2 Kantor (${store.count52})', _MasterFilter.roster52),
      ],
    );

    final search = SizedBox(
      width: isWide ? 280 : double.infinity,
      child: TextField(
        onChanged: (v) => setState(() => _search = v.trim()),
        decoration: InputDecoration(
          hintText: 'Cari nama / ID / dept...',
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: MmiColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: MmiColors.border),
          ),
        ),
      ),
    );

    return isWide
        ? Row(children: [Expanded(child: chips), const SizedBox(width: 12), search])
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [search, const SizedBox(height: 10), chips],
          );
  }

  Widget _chip(String label, _MasterFilter f) {
    final selected = _filter == f;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = f),
      selectedColor: MmiColors.primarySoft,
      labelStyle: TextStyle(
        color: selected ? MmiColors.primaryDark : MmiColors.textMuted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12.5,
      ),
      side: BorderSide(color: selected ? MmiColors.primary : MmiColors.border),
    );
  }

  Widget _buildRowCard(MasterEmployee emp, bool isWide) {
    final is63 = emp.rosterType == RosterType.roster63;
    final ter = PayrollEngine.resolveAutoTerCategory(emp.maritalStatus);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              emp.fullName,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: MmiColors.textDark,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: is63 ? const Color(0xFFDBEAFE) : const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: is63 ? MmiColors.primaryDark : MmiColors.accent,
                ),
              ),
              child: Text(
                is63 ? '6:3 Lapangan' : '5:2 Kantor',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: is63 ? MmiColors.primaryDark : const Color(0xFF0369A1),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: MmiColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: MmiColors.border),
              ),
              child: Text(
                '${emp.maritalStatus} (TER $ter)',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: MmiColors.textDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'ID: ${emp.userId.isEmpty ? '-' : emp.userId} \u2022 Dept: ${emp.department.isEmpty ? '-' : emp.department} \u2022 Gapok: ${_fmtRp(emp.basicSalary)} \u2022 BPJS Tambahan: +${emp.bpjsKesExtraDeps}%',
          style: const TextStyle(fontSize: 12.5, color: MmiColors.textMuted),
        ),
      ],
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: () => _openEditor(existing: emp),
          icon: const Icon(Icons.edit_outlined, size: 17),
          label: const Text('Edit'),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Hapus dari Master',
          onPressed: () => _confirmDelete(emp),
          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFC62828)),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: isWide
              ? Row(children: [Expanded(child: info), const SizedBox(width: 12), actions])
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [info, const SizedBox(height: 10), actions],
                ),
        ),
      ),
    );
  }
}