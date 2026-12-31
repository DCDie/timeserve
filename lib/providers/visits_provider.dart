import 'package:flutter/foundation.dart';
import '../models/visit.dart';
import '../services/storage_service.dart';

class VisitsProvider with ChangeNotifier {
  final StorageService _storageService;
  List<Visit> _visits = [];
  bool _isLoading = false;

  // Selected month for statistics (defaults to current month)
  DateTime _selectedMonth = DateTime.now();

  // Cached statistics
  int _currentMonthReturnVisits = 0;
  int _currentMonthStudies = 0;
  double _currentMonthHourCredit = 0.0;
  String _currentMonthNote = '';
  int _currentYearReturnVisits = 0;
  int _currentYearStudies = 0;
  List<String> _currentMonthStudyNames = [];

  VisitsProvider(this._storageService) {
    _storageService.visitRecordsRevision.addListener(_onVisitRecordsChanged);
    loadVisits();
  }

  @override
  void dispose() {
    _storageService.visitRecordsRevision.removeListener(_onVisitRecordsChanged);
    super.dispose();
  }

  void _onVisitRecordsChanged() {
    _updateStatisticsForSelectedMonth();
    notifyListeners();
  }

  List<Visit> get visits => _visits;
  bool get isLoading => _isLoading;
  DateTime get selectedMonth => _selectedMonth;

  int get currentMonthReturnVisits => _currentMonthReturnVisits;
  int get currentMonthStudies => _currentMonthStudies;
  double get currentMonthHourCredit => _currentMonthHourCredit;
  String get currentMonthNote => _currentMonthNote;
  int get currentYearReturnVisits => _currentYearReturnVisits;
  int get currentYearStudies => _currentYearStudies;

  /// Имена из автоподсчёта за выбранный месяц, даже если число задано вручную.
  List<String> get currentMonthStudyNames => _currentMonthStudyNames;

  bool hasManualStudies(DateTime month) => _storageService
      .hasManualStudiesOverrideForMonth(month.year, month.month);

  /// Установить выбранный месяц и обновить статистику
  void setSelectedMonth(DateTime month) {
    _selectedMonth = DateTime(month.year, month.month);
    _updateStatisticsForSelectedMonth();
    notifyListeners();
  }

  /// Обновить статистику для выбранного месяца
  void _updateStatisticsForSelectedMonth() {
    _currentMonthReturnVisits = _storageService.getReturnVisitsForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthStudies = _storageService.getEffectiveStudiesForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthStudyNames = [
      for (final visit in _storageService.getAutoStudyVisitsForMonth(
        _selectedMonth.year,
        _selectedMonth.month,
      ))
        visit.personName,
    ];
    // Show the total DHD credit (manual monthly + per-day entries) as
    // raw, uncapped value — the cap only affects the hours total.
    _currentMonthHourCredit = _storageService.getCreditHoursForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthNote = _storageService.getManualNoteForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );

    // Update yearly statistics
    final now = DateTime.now();
    _currentYearReturnVisits = _storageService.getReturnVisitsForYear(now.year);
    _currentYearStudies = _storageService.getStudiesForServiceYear(
      referenceDate: now,
    );
  }

  int getEffectiveStudiesForMonth(int year, int month) {
    return _storageService.getEffectiveStudiesForMonth(year, month);
  }

  double getCreditHoursForMonth(int year, int month) {
    return _storageService.getCreditHoursForMonth(year, month);
  }

  String getManualNoteForMonth(int year, int month) {
    return _storageService.getManualNoteForMonth(year, month);
  }

  Future<void> setManualStudies(DateTime month, int value) async {
    if (value < 0) throw ArgumentError('Manual studies cannot be negative');
    await _storageService.setManualStudiesForMonth(month.year, month.month, value);
    _updateStatisticsForSelectedMonth();
    notifyListeners();
  }

  Future<void> clearManualStudies(DateTime month) async {
    await _storageService.clearManualStudiesForMonth(month.year, month.month);
    _updateStatisticsForSelectedMonth();
    notifyListeners();
  }

  Future<void> setManualNote(DateTime month, String note) async {
    await _storageService.setManualNoteForMonth(month.year, month.month, note);
    _updateStatisticsForSelectedMonth();
    notifyListeners();
  }

  Future<void> loadVisits() async {
    _isLoading = true;
    notifyListeners();

    _visits = _storageService.getAllVisits();
    _visits.sort((a, b) => b.date.compareTo(a.date));

    // Update cached statistics for selected month
    _updateStatisticsForSelectedMonth();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addVisit(Visit visit) async {
    await _storageService.addVisit(visit);
    await loadVisits();
  }

  Future<void> updateVisit(Visit visit) async {
    await _storageService.updateVisit(visit);
    await loadVisits();
  }

  Future<void> deleteVisit(String id) async {
    await _storageService.deleteVisit(id);
    await loadVisits();
  }
}
