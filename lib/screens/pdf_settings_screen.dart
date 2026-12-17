import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../engine/brand_store.dart';
import '../theme/mmi_theme.dart';

class PdfSettingsScreen extends StatefulWidget {
  const PdfSettingsScreen({super.key});

  @override
  State<PdfSettingsScreen> createState() => _PdfSettingsScreenState();
}

class _PdfSettingsScreenState extends State<PdfSettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _roleCtrl = TextEditingController();
  final _store = BrandStore.instance;

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = _store.signerName;
    _roleCtrl.text = _store.signerRole;
    _store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    _nameCtrl.dispose();
    _roleCtrl.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickImage({required bool isLogo}) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg'],
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;

    if (isLogo) {
      await _store.setLogo(bytes);
    } else {
      await _store.setStampSig(bytes);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isLogo
              ? 'Logo MMI kustom berhasil disimpan untuk PDF.'
              : 'Stempel & TTD kustom berhasil disimpan untuk PDF.',
        ),
      ),
    );
  }

  Future<void> _saveSigner() async {
    await _store.setSigner(name: _nameCtrl.text, role: _roleCtrl.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nama & jabatan penandatangan disimpan.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MmiColors.surface,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pengaturan PDF',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: MmiColors.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Atur logo perusahaan, stempel, tanda tangan, dan nama penandatangan PDF.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF4A5568)),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: MediaQuery.of(context).size.width < 460 ? double.infinity : 390,
                      child: _buildAssetCard(
                        title: 'Logo MMI (Header PDF)',
                        subtitle:
                            'Kop Slip Gaji & Time Sheet',
                        badgeText: _store.hasCustomLogo ? 'Kustom' : 'Bawaan MMI',
                        bytes: _store.logoBytes,
                        onUpload: () => _pickImage(isLogo: true),
                        onReset: _store.hasCustomLogo
                            ? () => _store.setLogo(null)
                            : null,
                      ),
                    ),
                    SizedBox(
                      width: MediaQuery.of(context).size.width < 460 ? double.infinity : 390,
                      child: _buildAssetCard(
                        title: 'Stempel & TTD (Prepared by)',
                        subtitle:
                            'Kolom Prepared by pada Slip Gaji',
                        badgeText: _store.hasCustomStamp ? 'Kustom' : 'Bawaan MMI',
                        bytes: _store.stampSigBytes,
                        onUpload: () => _pickImage(isLogo: false),
                        onReset: _store.hasCustomStamp
                            ? () => _store.setStampSig(null)
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: MmiColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Penandatangan Slip Gaji (Prepared by)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: MmiColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nama Penandatangan',
                                  hintText: 'Ricky Kurniawan',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _roleCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Jabatan',
                                  hintText: 'Admin OS',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            onPressed: _saveSigner,
                            icon: const Icon(Icons.save_outlined, size: 18),
                            label: const Text('Simpan Penandatangan'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: MmiColors.primary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssetCard({
    required String title,
    required String subtitle,
    required String badgeText,
    required Uint8List? bytes,
    required VoidCallback onUpload,
    required VoidCallback? onReset,
  }) {
    final isCustom = onReset != null;
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: MmiColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: MmiColors.textDark,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isCustom
                        ? const Color(0xFFFFF3E0)
                        : MmiColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isCustom
                          ? const Color(0xFFE65100)
                          : MmiColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              alignment: Alignment.center,
              child: bytes == null
                  ? const Text(
                      'Belum diunggah',
                      style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image.memory(bytes, fit: BoxFit.contain),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onUpload,
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Ganti PNG/JPG'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MmiColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                if (onReset != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.restore, size: 18),
                    label: const Text('Reset MMI'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MmiColors.primary,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}