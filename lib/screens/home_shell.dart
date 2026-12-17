import 'package:flutter/material.dart';
import '../theme/mmi_theme.dart';
import 'master_karyawan_screen.dart';
import 'pdf_settings_screen.dart';
import 'rekap_finger_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.of(context).size.width < 560;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: isPhone ? 68 : 74,
          elevation: 0,
          backgroundColor: MmiColors.primaryDark,
          foregroundColor: Colors.white,
          titleSpacing: isPhone ? 14 : 22,
          title: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isPhone ? 9 : 11,
                    vertical: isPhone ? 7 : 8,
                  ),
                  decoration: BoxDecoration(
                    color: MmiColors.primary,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.white,
                        offset: Offset(2, 2),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Text(
                    'Ssyam',
                    style: TextStyle(
                      fontSize: isPhone ? 13 : 14.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.2,
                      color: Colors.white,
                      height: 1.0,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Support by Syam',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isPhone ? 16 : 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isPhone
                            ? 'Admin HR \u2022 Rekap & Slip'
                            : 'Admin HR \u2022 Rekap Finger, TS & Slip Gaji',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: MmiColors.primarySoft,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            Padding(
              padding: EdgeInsets.only(right: isPhone ? 14 : 22),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isPhone ? 8 : 11,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: MmiColors.primary,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  isPhone ? 'v1' : 'PROTOTYPE',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: MmiColors.border, width: 2),
                  bottom: BorderSide(color: MmiColors.border, width: 2),
                ),
              ),
              child: TabBar(
                isScrollable: !isPhone,
                tabAlignment: isPhone ? TabAlignment.fill : TabAlignment.start,
                labelPadding: EdgeInsets.symmetric(horizontal: isPhone ? 4 : 20),
                labelColor: MmiColors.primary,
                unselectedLabelColor: MmiColors.textDark,
                indicatorColor: MmiColors.primary,
                indicatorWeight: 3.5,
                dividerColor: Colors.transparent,
                labelStyle: TextStyle(
                  fontSize: isPhone ? 11.5 : 13,
                  fontWeight: FontWeight.w800,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: isPhone ? 11.5 : 13,
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(
                    icon: Icon(Icons.fingerprint_rounded, size: 18),
                    iconMargin: EdgeInsets.only(bottom: 3),
                    text: 'Rekap Finger',
                  ),
                  Tab(
                    icon: Icon(Icons.badge_outlined, size: 18),
                    iconMargin: EdgeInsets.only(bottom: 3),
                    text: 'Master Karyawan',
                  ),
                  Tab(
                    icon: Icon(Icons.tune_rounded, size: 18),
                    iconMargin: EdgeInsets.only(bottom: 3),
                    text: 'Pengaturan PDF',
                  ),
                ],
              ),
            ),
          ),
        ),
        body: const TabBarView(
          children: [
            RekapFingerScreen(),
            MasterKaryawanScreen(),
            PdfSettingsScreen(),
          ],
        ),
      ),
    );
  }
}