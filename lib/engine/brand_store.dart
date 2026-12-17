import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'default_brand_assets.dart';

class BrandStore extends ChangeNotifier {
  BrandStore._();
  static final BrandStore instance = BrandStore._();

  static const _kLogo = 'mmi_brand_logo_b64';
  static const _kStamp = 'mmi_brand_stamp_b64';
  static const _kSignerName = 'mmi_brand_signer_name';
  static const _kSignerRole = 'mmi_brand_signer_role';

  static final Uint8List _defaultLogoBytes = base64Decode(kDefaultMmiLogoBase64);
  static final Uint8List _defaultStampBytes = base64Decode(kDefaultMmiStampBase64);

  Uint8List? _customLogoBytes;
  Uint8List? _customStampBytes;
  String _signerName = 'Ricky Kurniawan';
  String _signerRole = 'Admin OS';
  bool _initialized = false;

  Uint8List? get logoBytes => _customLogoBytes ?? _defaultLogoBytes;
  Uint8List? get stampSigBytes => _customStampBytes ?? _defaultStampBytes;
  bool get hasCustomLogo => _customLogoBytes != null;
  bool get hasCustomStamp => _customStampBytes != null;
  String get signerName => _signerName;
  String get signerRole => _signerRole;

  Future<void> init() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final logoB64 = prefs.getString(_kLogo);
    final stampB64 = prefs.getString(_kStamp);
    if (logoB64 != null && logoB64.isNotEmpty) {
      try {
        _customLogoBytes = base64Decode(logoB64);
      } catch (_) {
        _customLogoBytes = null;
      }
    }
    if (stampB64 != null && stampB64.isNotEmpty) {
      try {
        _customStampBytes = base64Decode(stampB64);
      } catch (_) {
        _customStampBytes = null;
      }
    }
    _signerName = prefs.getString(_kSignerName) ?? 'Ricky Kurniawan';
    _signerRole = prefs.getString(_kSignerRole) ?? 'Admin OS';
    _initialized = true;
    notifyListeners();
  }

  Future<void> setLogo(Uint8List? bytes) async {
    _customLogoBytes = (bytes == null || bytes.isEmpty) ? null : bytes;
    final prefs = await SharedPreferences.getInstance();
    if (_customLogoBytes == null) {
      await prefs.remove(_kLogo);
    } else {
      await prefs.setString(_kLogo, base64Encode(_customLogoBytes!));
    }
    notifyListeners();
  }

  Future<void> setStampSig(Uint8List? bytes) async {
    _customStampBytes = (bytes == null || bytes.isEmpty) ? null : bytes;
    final prefs = await SharedPreferences.getInstance();
    if (_customStampBytes == null) {
      await prefs.remove(_kStamp);
    } else {
      await prefs.setString(_kStamp, base64Encode(_customStampBytes!));
    }
    notifyListeners();
  }

  Future<void> setSigner({required String name, required String role}) async {
    _signerName = name.trim().isEmpty ? 'Ricky Kurniawan' : name.trim();
    _signerRole = role.trim().isEmpty ? 'Admin OS' : role.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSignerName, _signerName);
    await prefs.setString(_kSignerRole, _signerRole);
    notifyListeners();
  }
}