import 'package:flutter/material.dart';
import '../theme/mmi_theme.dart';

class EmptyMenuScreen extends StatelessWidget {
  final String title;
  final int menuNumber;

  const EmptyMenuScreen({
    super.key,
    required this.title,
    required this.menuNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: MmiColors.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.dashboard_customize_outlined,
                      color: MmiColors.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: MmiColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Slot Menu $menuNumber disiapkan kosong untuk modul Admin HR berikutnya.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: MmiColors.textMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}