import 'package:flutter/foundation.dart';
import '../models/visit_record.dart';
import '../services/storage_service.dart';

class VisitRecordsProvider with ChangeNotifier {
  final StorageService _storageService;
  List<VisitRecord> _records = [];
  bool _isLoading = false;

  VisitRecordsProvider(this._storageService);

  List<VisitRecord> get records => _records;
  bool get isLoading => _isLoading;

  Future<void> loadRecordsForVisit(String visitId) async {
    _isLoading = true;
    notifyListeners();
    
    _records = _storageService.getVisitRecords(visitId);
    _records.sort((a, b) => b.date.compareTo(a.date));
    
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addRecord(VisitRecord record) async {
    await _storageService.addVisitRecord(record);
    await loadRecordsForVisit(record.visitId);
  }

  Future<void> updateRecord(VisitRecord record) async {
    await _storageService.updateVisitRecord(record);
    await loadRecordsForVisit(record.visitId);
  }

  Future<void> deleteRecord(String id, String visitId) async {
    await _storageService.deleteVisitRecord(id);
    await loadRecordsForVisit(visitId);
  }
}

