import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../engine/finger_parser.dart';
import '../engine/master_store.dart';
import '../engine/payroll_engine.dart';
import '../engine/session_store.dart';
import '../theme/mmi_theme.dart';
import 'slip_final_screen.dart';
import 'ts_detail_screen.dart';

enum _PackageFilter { all, roster63, roster52, failedFinger }

class RekapFingerScreen extends StatefulWidget {
  const RekapFingerScreen({super.key});

  @override
  State<RekapFingerScreen> createState() => _RekapFingerScreenState();
}

class _RekapFingerScreenState extends State<RekapFingerScreen>
    with AutomaticKeepAliveClientMixin {
  FingerImportResult? _result;
  bool _isLoading = false;
  String? _errorMsg;
  String? _syncNotice;
  String _searchQuery = '';
  _PackageFilter _filter = _PackageFilter.all;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    MasterStore.instance.addListener(_onMasterChanged);
    _result = SessionStore.instance.activeResult;
    SessionStore.instance.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    MasterStore.instance.removeListener(_onMasterChanged);
    SessionStore.instance.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) {
      setState(() {
        _result = SessionStore.instance.activeResult;
      });
    }
  }

  void _onMasterChanged() {
    final res = _result;
    if (res == null) return;
    for (final pkg in res.packages) {
      final m = MasterStore.instance.findByName(pkg.fullName);
      if (m != null) {
        MasterStore.instance.applyMasterToPackage(m, pkg);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickAndImportExcel() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _syncNotice = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      if (file == null) {
        setState(() => _isLoading = false);
        return;
      }
      final bytes = await file.readAsBytes();
      final parsed = FingerParser.parseXlsx(bytes, file.name);
      final sync = await MasterStore.instance.syncFromImport(parsed.packages);
      await SessionStore.instance.saveActiveResult(parsed);
      setState(() {
        _result = parsed;
        _isLoading = false;
        _filter = _PackageFilter.all;
        _searchQuery = '';
        _syncNotice =
            'Master Karyawan: ${sync.appliedFromMaster} dimuat dari master, ${sync.newlyRecorded} karyawan baru otomatis terekam.';
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMsg = 'Gagal membaca Excel: $e';
      });
    }
  }

  Future<void> _toggleRoster(EmployeePackage pkg) async {
    setState(() {
      pkg.rosterType = pkg.rosterType == RosterType.roster63
          ? RosterType.roster52
          : RosterType.roster63;
      FingerParser.recomputePackage(pkg, resetManual: false);
    });
    await MasterStore.instance.saveFromPackage(pkg);
    await SessionStore.instance.saveCurrent();
    if (mounted) {
      final label = pkg.rosterType == RosterType.roster63 ? '6:3 Lapangan' : '5:2 Kantor';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${pkg.fullName} diubah ke $label & disimpan ke Master Karyawan.'),
          backgroundColor: MmiColors.primaryDark,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  List<EmployeePackage> get _filteredPackages {
    final list = _result?.packages ?? const <EmployeePackage>[];
    return list.where((p) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final match = p.fullName.toLowerCase().contains(q) ||
            p.userId.toLowerCase().contains(q);
        if (!match) return false;
      }
      switch (_filter) {
        case _PackageFilter.all:
          return true;
        case _PackageFilter.roster63:
          return p.rosterType == RosterType.roster63;
        case _PackageFilter.roster52:
          return p.rosterType == RosterType.roster52;
        case _PackageFilter.failedFinger:
          return p.totalFailedFinger > 0;
      }
    }).toList();
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return '-';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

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


  @override
  Widget build(BuildContext context) {
    super.build(context);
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
                  _buildActionBanner(isWide),
                  _buildSessionHistoryStrip(isWide),
                  if (_syncNotice != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF6EE7B7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline,
                              size: 18, color: Color(0xFF047857)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _syncNotice!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF065F46),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_errorMsg != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        _errorMsg!,
                        style: const TextStyle(color: Color(0xFF991B1B)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  _buildSummaryStrip(isWide),
                  const SizedBox(height: 18),
                  if (_result == null)
                    _buildEmptyPackageState()
                  else ...[
                    _buildFilterBar(isWide),
                    const SizedBox(height: 12),
                    _buildPackageList(isWide),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionBanner(bool isWide) {
    final res = _result;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: MmiColors.primarySoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            res == null
                ? 'REKAP FINGER'
                : 'FILE AKTIF: ${res.fileName} (${_fmtDate(res.periodStart)} - ${_fmtDate(res.periodEnd)})',
            style: const TextStyle(
              color: MmiColors.primaryDark,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          res == null
              ? 'Rekap Finger & Penggajian'
              : res.reportTitle,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: MmiColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Import data absensi (.xlsx) untuk rekap Time Sheet dan Slip Gaji.',
          style: TextStyle(
            fontSize: 13.5,
            color: MmiColors.textMuted,
            height: 1.45,
          ),
        ),
      ],
    );

    final actionButton = FilledButton.icon(
      onPressed: _isLoading ? null : _pickAndImportExcel,
      icon: _isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.upload_file_rounded, size: 20),
      label: Text(
        res == null ? 'Import Data Mentah (.xlsx)' : 'Ganti File Excel (.xlsx)',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: info),
                  const SizedBox(width: 20),
                  actionButton,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  info,
                  const SizedBox(height: 16),
                  actionButton,
                ],
              ),
      ),
    );
  }

  Widget _buildSummaryStrip(bool isWide) {
    final res = _result;
    final items = [
      (
        'Total Karyawan',
        '${res?.totalEmployees ?? 0}',
        Icons.people_outline_rounded,
        MmiColors.primary,
      ),
      (
        'Lapangan (6:3)',
        '${res?.totalRoster63 ?? 0}',
        Icons.engineering_outlined,
        MmiColors.primaryDark,
      ),
      (
        'Kantor (5:2)',
        '${res?.totalRoster52 ?? 0}',
        Icons.business_center_outlined,
        MmiColors.accent,
      ),
      (
        'Gagal Finger',
        '${res?.totalFailedFingerDays ?? 0}',
        Icons.warning_amber_rounded,
        const Color(0xFFD97706),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 4 : 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 86,
      ),
      itemBuilder: (context, i) {
        final (label, value, icon, color) = items[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: MmiColors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: MmiColors.textDark,
                        ),
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: MmiColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(bool isWide) {
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _chip('Semua (${_result!.totalEmployees})', _PackageFilter.all),
        _chip('6:3 Lapangan (${_result!.totalRoster63})', _PackageFilter.roster63),
        _chip('5:2 Kantor (${_result!.totalRoster52})', _PackageFilter.roster52),
        _chip('Gagal Finger', _PackageFilter.failedFinger),
      ],
    );

    final searchBox = SizedBox(
      width: isWide ? 280 : double.infinity,
      child: TextField(
        onChanged: (v) => setState(() => _searchQuery = v.trim()),
        decoration: InputDecoration(
          hintText: 'Cari nama atau ID karyawan...',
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
        ? Row(
            children: [
              Expanded(child: chips),
              const SizedBox(width: 12),
              searchBox,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchBox,
              const SizedBox(height: 10),
              chips,
            ],
          );
  }

  Widget _chip(String label, _PackageFilter target) {
    final selected = _filter == target;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = target),
      selectedColor: MmiColors.primarySoft,
      labelStyle: TextStyle(
        color: selected ? MmiColors.primaryDark : MmiColors.textMuted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12.5,
      ),
      side: BorderSide(
        color: selected ? MmiColors.primary : MmiColors.border,
      ),
    );
  }

  Widget _buildPackageList(bool isWide) {
    final list = _filteredPackages;
    if (list.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Center(
            child: Text(
              'Tidak ada karyawan yang cocok dengan filter.',
              style: TextStyle(color: MmiColors.textMuted),
            ),
          ),
        ),
      );
    }

    return Column(
      children: list.map((pkg) => _buildEmployeeCard(pkg, isWide)).toList(),
    );
  }

  Widget _buildEmployeeCard(EmployeePackage pkg, bool isWide) {
    final is63 = pkg.rosterType == RosterType.roster63;
    final failCount = pkg.totalFailedFinger;

    final headerRow = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          pkg.fullName,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: MmiColors.textDark,
          ),
        ),
        InkWell(
          onTap: () => _toggleRoster(pkg),
          borderRadius: BorderRadius.circular(20),
          child: Tooltip(
            message: 'Klik untuk ubah 6:3 / 5:2 (otomatis simpan ke Master)',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: is63 ? const Color(0xFFDBEAFE) : const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: is63 ? MmiColors.primaryDark : MmiColors.accent,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    is63 ? '6:3 Lapangan' : '5:2 Kantor',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: is63 ? MmiColors.primaryDark : const Color(0xFF0369A1),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.swap_horiz_rounded,
                      size: 14, color: MmiColors.primaryDark),
                ],
              ),
            ),
          ),
        ),
        if (failCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: Text(
              '$failCount Gagal Finger',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB45309),
              ),
            ),
          ),
      ],
    );

    final statsText =
        'ID: ${pkg.userId} \u2022 Dept: ${pkg.department} \u2022 Hadir: ${pkg.totalWorkDays} hari \u2022 OT: ${pkg.totalOtUnits.toStringAsFixed(1)} unit \u2022 Est. Lembur: ${_fmtRp(pkg.estimatedOvertimePay)}';

    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TsDetailScreen(package: pkg))); if (mounted) setState(() {}); },
          icon: const Icon(Icons.edit_calendar_rounded, size: 17),
          label: const Text('Produk 1: TS / Edit'),
        ),
        FilledButton.icon(
          onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => SlipFinalScreen(package: pkg))); if (mounted) setState(() {}); },
          icon: const Icon(Icons.receipt_long_rounded, size: 17),
          label: const Text('Produk 2: Slip Final'),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: isWide
              ? Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          headerRow,
                          const SizedBox(height: 6),
                          Text(
                            statsText,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: MmiColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    buttons,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerRow,
                    const SizedBox(height: 6),
                    Text(
                      statsText,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: MmiColors.textMuted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    buttons,
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildEmptyPackageState() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: MmiColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.fingerprint_rounded,
                size: 34,
                color: MmiColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum Ada Data Finger Diimpor',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: MmiColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Klik "Import Data Mentah (.xlsx)" dan pilih file SMG.xlsx untuk menghasilkan paket per karyawan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: MmiColors.textMuted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtDateTimeShort(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final mn = d.minute.toString().padLeft(2, '0');
    return '$dd/$mm $hh:$mn';
  }

  Future<void> _confirmDeleteArchive(SavedFileSession s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Arsip File?'),
        content: Text(
          'Hapus "${s.displayLabel}" beserta revisi di dalamnya? Data Master Karyawan tetap aman.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await SessionStore.instance.deleteFile(s.id);
    }
  }

  Widget _buildSessionHistoryStrip(bool isWide) {
    final files = SessionStore.instance.savedFiles;
    final activeId = SessionStore.instance.activeSession?.id;
    final savedAt = SessionStore.instance.lastSavedAt;
    final history = SessionStore.instance.exportHistory;
    if (files.isEmpty && history.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: MmiTheme.brutalBox(
        color: MmiColors.primarySoft,
        radius: 10,
        borderWidth: 2,
        shadowOffset: 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.folder_copy_outlined, size: 17, color: MmiColors.textDark),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  savedAt != null
                      ? 'Arsip File (${files.length}) \u2022 Tersimpan ${_fmtDateTimeShort(savedAt)}'
                      : 'Arsip File (${files.length})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: MmiColors.textDark,
                  ),
                ),
              ),
              if (history.isNotEmpty)
                InkWell(
                  onTap: () => SessionStore.instance.clearExportHistory(),
                  child: const Text(
                    'Bersihkan Export',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: MmiColors.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
            ],
          ),
          if (files.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: files.map((f) {
                final isActive = f.id == activeId;
                return Container(
                  decoration: BoxDecoration(
                    color: isActive ? MmiColors.primary : Colors.white,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: MmiColors.border, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: isActive
                            ? null
                            : () => SessionStore.instance.switchToFile(f.id),
                        borderRadius: BorderRadius.circular(7),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(9, 5, 4, 5),
                          child: Text(
                            f.displayLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isActive ? Colors.white : MmiColors.textDark,
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _confirmDeleteArchive(f),
                        borderRadius: BorderRadius.circular(7),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 5, 7, 5),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: isActive ? Colors.white : MmiColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Export Terakhir:',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: MmiColors.textDark,
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: history.take(6).map((h) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: MmiColors.border, width: 1.5),
                  ),
                  child: Text(
                    '${h.empName} \u2022 ${h.productType} (${_fmtDateTimeShort(h.exportedAt)})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: MmiColors.textDark,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}