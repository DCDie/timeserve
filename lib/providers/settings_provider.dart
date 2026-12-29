import 'package:flutter/foundation.dart';
import '../models/user_settings.dart';
import '../services/storage_service.dart';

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

  Future<void> updateServiceType(ServiceType serviceType) async {
    _settings.serviceType = serviceType;
    await _storageService.saveUserSettings(_settings);
    notifyListeners();
  }

  Future<void> updateStandCredentials({
    String? websiteUrl,
    String? username,
    String? password,
  }) async {
    if (websiteUrl != null) {
      _settings.standWebsiteUrl = websiteUrl;
    }
    if (username != null) {
      _settings.standUsername = username;
    }
    if (password != null) {
      _settings.standPassword = password;
    }
    await _storageService.saveUserSettings(_settings);
    notifyListeners();
  }

  void clearStandCredentials() {
    _settings.standWebsiteUrl = null;
    _settings.standUsername = null;
    _settings.standPassword = null;
    _storageService.saveUserSettings(_settings);
    notifyListeners();
  }
}

