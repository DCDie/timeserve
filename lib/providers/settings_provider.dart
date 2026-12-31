import 'package:flutter/foundation.dart';
import '../models/user_settings.dart';
import '../services/storage_service.dart';
import '../utils/app_accent.dart';

class SettingsProvider with ChangeNotifier {
  final StorageService _storageService;
  late UserSettings _settings;

  SettingsProvider(this._storageService) {
    _settings = _storageService.getUserSettings();
  }

  UserSettings get settings => _settings;
  int? get monthlyHourGoal => _settings.monthlyHourGoal;
  int? get yearlyHourGoal => _settings.yearlyHourGoal;
  String get serviceTypeName => _settings.serviceTypeName;
  AppAccent get accent => AppAccent.fromName(_settings.accentColor);

  /// После замены записей из копии.
  void reload() {
    _settings = _storageService.getUserSettings();
    notifyListeners();
  }

  Future<void> updateServiceType(ServiceType serviceType) async {
    _settings.serviceType = serviceType;
    await _storageService.saveUserSettings(_settings);
    notifyListeners();
  }

  Future<void> updateAccent(AppAccent accent) async {
    _settings.accentColor = accent.name;
    await _storageService.saveUserSettings(_settings);
    notifyListeners();
  }

  Future<void> savePendingStandLogin(String verifier) async {
    _settings.standPendingVerifier = verifier;
    _settings.standPendingSince = DateTime.now();
    await _storageService.saveUserSettings(_settings);
  }

  Future<void> clearPendingStandLogin() async {
    _settings.standPendingVerifier = null;
    _settings.standPendingSince = null;
    await _storageService.saveUserSettings(_settings);
  }

  /// Сессия заменяет пароль, сохранённый прежними версиями.
  Future<void> saveStandSession({
    required String websiteUrl,
    required String session,
    required String name,
  }) async {
    _settings.standWebsiteUrl = websiteUrl;
    _settings.standUsername = null;
    _settings.standPassword = null;
    _settings.standSession = session;
    _settings.standDisplayName = name;
    await _storageService.saveUserSettings(_settings);
    notifyListeners();
  }

  void clearStandCredentials() {
    _settings.standWebsiteUrl = null;
    _settings.standUsername = null;
    _settings.standPassword = null;
    _settings.standSession = null;
    _settings.standDisplayName = null;
    _settings.standPendingVerifier = null;
    _settings.standPendingSince = null;
    _storageService.saveUserSettings(_settings);
    notifyListeners();
  }
}
