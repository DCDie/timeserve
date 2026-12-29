import 'package:flutter/foundation.dart';
import '../models/examination.dart';
import '../services/storage_service.dart';

class ExaminationsProvider with ChangeNotifier {
  final StorageService _storageService;
  List<Examination> _examinations = [];
  bool _isLoading = false;

  ExaminationsProvider(this._storageService) {
    loadExaminations();
  }

  List<Examination> get examinations => _examinations;
  bool get isLoading => _isLoading;

  Future<void> loadExaminations() async {
    _isLoading = true;
    notifyListeners();
    
    _examinations = _storageService.getAllExaminations();
    _examinations.sort((a, b) => b.date.compareTo(a.date));
    
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addExamination(Examination examination) async {
    await _storageService.addExamination(examination);
    await loadExaminations();
  }

  Future<void> updateExamination(Examination examination) async {
    await _storageService.updateExamination(examination);
    await loadExaminations();
  }

  Future<void> deleteExamination(String id) async {
    await _storageService.deleteExamination(id);
    await loadExaminations();
  }
}

