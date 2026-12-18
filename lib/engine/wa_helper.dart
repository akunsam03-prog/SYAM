import 'wa_opener_stub.dart'
    if (dart.library.js_interop) 'wa_opener_web.dart';

class WaHelper {
  static const String slipTemplate =
      'Terlampir slip gaji bulan ini, ketidaksesuaian atau revisi harap segera diinfokan kepada saya, terimakasih';
  static const String tsTemplate =
      'Terlampir timesheet bulan ini, ketidaksesuaian atau revisi harap segera diinfokan kepada saya, terimakasih';

  static String normalizePhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    } else if (digits.startsWith('8')) {
      digits = '62$digits';
    }
    return digits;
  }

  static String buildUrl({required String rawPhone, required String message}) {
    final phone = normalizePhone(rawPhone);
    final encoded = Uri.encodeComponent(message.trim());
    if (phone.isEmpty) {
      return 'https://wa.me/?text=$encoded';
    }
    return 'https://wa.me/$phone?text=$encoded';
  }

  static void openWhatsApp({required String rawPhone, required String message}) {
    openExternalUrl(buildUrl(rawPhone: rawPhone, message: message));
  }

  static void downloadJsonFile(String filename, String jsonContent) {
    downloadTextFile(filename, jsonContent);
  }
}