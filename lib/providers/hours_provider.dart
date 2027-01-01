import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/hour_entry.dart';
import '../services/storage_service.dart';

class HoursProvider with ChangeNotifier {
  final StorageService _storageService;
  List<HourEntry> _hourEntries = [];
  bool _isLoading = false;

  // Timer state
  bool _isTimerRunning = false;
  DateTime? _timerStartTime;
  Timer? _timer;

  final DateTime Function() _now;

  // Last known calendar day, see refreshToday
  late DateTime _today;

  // Selected month for statistics (defaults to current month)
  late DateTime _selectedMonth;

  // Selected day for filtering entries (defaults to today)
  late DateTime _selectedDay;

  // Cached statistics
  double _currentMonthHours = 0.0;
  int _currentMonthVideo = 0;
  int _currentMonthBooks = 0;
  int _currentMonthJournals = 0;
  int _currentMonthBrochures = 0;
  int _currentMonthBooklets = 0;
  int _currentMonthInvitations = 0;

  HoursProvider(this._storageService, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    _today = _dayOf(_now());
    _selectedDay = _today;
    _selectedMonth = DateTime(_today.year, _today.month);
    // Таймер переживает выгрузку приложения системой.
    final storedStart = _storageService.timerStart;
    if (storedStart != null) {
      _runTimer(storedStart);
    }
    loadHourEntries();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<HourEntry> get hourEntries => _hourEntries;
  bool get isLoading => _isLoading;
  bool get isTimerRunning => _isTimerRunning;
  DateTime? get timerStartTime => _timerStartTime;
  DateTime get selectedMonth => _selectedMonth;
  DateTime get selectedDay => _selectedDay;

  double get currentMonthHours => _currentMonthHours;
  int get currentMonthVideo => _currentMonthVideo;
  int get currentMonthBooks => _currentMonthBooks;
  int get currentMonthJournals => _currentMonthJournals;
  int get currentMonthBrochures => _currentMonthBrochures;
  int get currentMonthBooklets => _currentMonthBooklets;
  int get currentMonthInvitations => _currentMonthInvitations;

  /// Получить количество часов за указанный месяц с правилом 55-часового
  /// потолка. Удобно для расчётов «на темпе ли мы», когда нужно
  /// исключить текущий месяц из суммы.
  double getHoursForMonth(int year, int month) {
    return _storageService.getHoursForMonth(year, month);
  }

  /// Сумма «обычных» часов (HourEntry.hours) за указанный месяц без
  /// учёта ДХД и без 55-часового потолка — для отдельной карточки в
  /// статистике.
  double getRegularEntryHoursForMonth(int year, int month) {
    return _storageService.getRegularEntryHoursForMonth(year, month);
  }

  /// Все записи часов за указанный месяц, отсортированные по дате
  /// (от раннего дня к позднему) — для списка реальных записей в статистике.
  List<HourEntry> getEntriesForMonth(int year, int month) {
    final entries = _hourEntries
        .where((e) => e.date.year == year && e.date.month == month)
        .toList();
    entries.sort((a, b) => a.date.compareTo(b.date));
    return entries;
  }

  /// Сумма «обычных» часов за служебный год без ДХД и без потолка.
  double get currentServiceYearRegularHours {
    return _storageService.getRegularEntryHoursForServiceYear();
  }

  /// Получить количество часов за текущий год
  double get currentYearHours {
    return _storageService.getCurrentServiceYearHours();
  }

  /// Получить количество часов за указанный год
  double getHoursForYear(int year) {
    return _storageService.getHoursForYear(year);
  }

  /// Получить статистику публикаций за текущий год
  int get currentYearVideo => _storageService.getCurrentYearVideo();
  int get currentYearBooks => _storageService.getCurrentYearBooks();
  int get currentYearJournals => _storageService.getCurrentYearJournals();
  int get currentYearBrochures => _storageService.getCurrentYearBrochures();
  int get currentYearBooklets => _storageService.getCurrentYearBooklets();
  int get currentYearInvitations => _storageService.getCurrentYearInvitations();

  ServiceYearPeriod get currentServiceYearPeriod =>
      _storageService.getServiceYearPeriod();

  /// Установить выбранный месяц и обновить статистику
  void setSelectedMonth(DateTime month) {
    _selectedMonth = DateTime(month.year, month.month);
    _updateStatisticsForSelectedMonth();

    // Обновляем выбранный день при смене месяца
    final now = _now();
    if (now.year == _selectedMonth.year && now.month == _selectedMonth.month) {
      // Если сегодня в новом месяце, выбираем сегодня
      _selectedDay = DateTime(now.year, now.month, now.day);
    } else {
      // Иначе выбираем первый день нового месяца
      _selectedDay = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    }

    notifyListeners();
  }

  /// Установить выбранный день
  void setSelectedDay(DateTime day) {
    _selectedDay = DateTime(day.year, day.month, day.day);
    // Обновляем месяц, если выбранный день в другом месяце
    if (_selectedDay.year != _selectedMonth.year ||
        _selectedDay.month != _selectedMonth.month) {
      _selectedMonth = DateTime(_selectedDay.year, _selectedDay.month);
      _updateStatisticsForSelectedMonth();
    }
    notifyListeners();
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Вызывать при возврате в приложение: если наступил новый день, а выбран был
  /// прежний «сегодня», выбор переезжает на новый. true — сменился выбранный
  /// месяц, и VisitsProvider.setSelectedMonth(selectedMonth) должен вызвать
  /// вызывающий.
  bool refreshToday() {
    final today = _dayOf(_now());
    if (today == _today) return false;
    final wasToday = _selectedDay == _today;
    _today = today;
    if (!wasToday) {
      notifyListeners();
      return false;
    }
    final month = _selectedMonth;
    setSelectedDay(today);
    return _selectedMonth != month;
  }

  /// Обновить статистику для выбранного месяца
  void _updateStatisticsForSelectedMonth() {
    _currentMonthHours = _storageService.getHoursForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthVideo = _storageService.getVideoForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthBooks = _storageService.getBooksForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthJournals = _storageService.getJournalsForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthBrochures = _storageService.getBrochuresForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthBooklets = _storageService.getBookletsForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
    _currentMonthInvitations = _storageService.getInvitationsForMonth(
      _selectedMonth.year,
      _selectedMonth.month,
    );
  }

  /// Получить текущее время таймера в минутах
  int get currentTimerMinutes {
    if (!_isTimerRunning || _timerStartTime == null) {
      return 0;
    }
    return _timerMinutesFromElapsed(_elapsed);
  }

  /// Получить текущее время таймера в часах
  double get currentTimerHours {
    return currentTimerMinutes / 60.0;
  }

  /// Получить отформатированное время таймера (HH:MM:SS)
  String get formattedTimerTime {
    if (!_isTimerRunning || _timerStartTime == null) {
      return '00:00:00';
    }
    final elapsed = _elapsed;
    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes.remainder(60);
    final seconds = elapsed.inSeconds.remainder(60);
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  /// Не меньше нуля: часы устройства могли перевести назад.
  Duration get _elapsed {
    final elapsed = DateTime.now().difference(_timerStartTime!);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// Рассчитать минуты таймера:
  /// 0-59 секунд -> 0 минут, 60+ секунд -> округление до ближайшей минуты
  int _timerMinutesFromElapsed(Duration elapsed) {
    final totalSeconds = elapsed.inSeconds;
    if (totalSeconds < 60) {
      return 0;
    }
    return (totalSeconds / 60).round();
  }

  /// Запустить таймер
  void startTimer() {
    if (_isTimerRunning) return;

    final start = DateTime.now();
    _runTimer(start);
    _saveTimer(start);

    notifyListeners();
  }

  void _runTimer(DateTime start) {
    _isTimerRunning = true;
    _timerStartTime = start;

    // Обновляем каждую секунду
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      notifyListeners();
    });
  }

  void _cancelTimer() {
    _isTimerRunning = false;
    _timer?.cancel();
    _timer = null;
  }

  // Обе записи уходят в Hive сразу, иначе поздняя затрёт новый запуск.
  Future<void> _writeTimer(
    DateTime? start, {
    DateTime? ended,
    bool saved = false,
  }) => Future.wait([
    if (ended != null) ...[
      for (final s in [
        ended.millisecondsSinceEpoch,
        ..._storageService.timerAliases,
      ])
        _storageService.addEndedTimer(s, saved),
      _storageService.setTimerAliases(const []),
    ],
    _storageService.setTimerStart(start),
  ]);

  Future<void> _saveTimer(
    DateTime? start, {
    DateTime? ended,
    bool saved = false,
  }) async {
    try {
      await _writeTimer(start, ended: ended, saved: saved);
    } catch (e) {
      debugPrint('Error saving timer start: $e');
    }
  }

  /// Для часов: [start] переносит запуск, null останавливает. Сначала диск,
  /// ошибка уходит наверх — без записи команду нельзя подтверждать.
  Future<void> setTimer(DateTime? start, {bool saved = false}) async {
    final ended = start == null && _isTimerRunning ? _timerStartTime : null;
    await _writeTimer(start, ended: ended, saved: saved);
    _cancelTimer();
    if (start == null) {
      _timerStartTime = null;
    } else {
      _runTimer(start);
    }
    notifyListeners();
  }

  /// Идёт ли сейчас таймер с запуском [start], своим или слитым с ним.
  bool isRunningTimer(int start) =>
      _isTimerRunning &&
      (_timerStartTime!.millisecondsSinceEpoch == start ||
          _storageService.timerAliases.contains(start));

  bool isTimerSaved(int start) =>
      _storageService.endedTimerSaved(start) == true;

  /// Время таймера [start] записано; другой, идущий сейчас, не трогаем.
  void finishTimer(int start) {
    if (isRunningTimer(start)) {
      stopTimer(saved: true);
    } else {
      _storageService
          .addEndedTimer(start, true)
          .catchError((Object e) => debugPrint('Error saving timer: $e'));
    }
  }

  /// Остановить таймер; [saved] — его время уже записано.
  void stopTimer({bool saved = false}) {
    if (!_isTimerRunning) return;

    final ended = _timerStartTime;
    _cancelTimer();
    _saveTimer(null, ended: ended, saved: saved);

    notifyListeners();
  }

  /// Сбросить таймер
  void resetTimer() {
    stopTimer();
    _timerStartTime = null;
    notifyListeners();
  }

  Future<void> loadHourEntries() async {
    _isLoading = true;
    notifyListeners();

    _hourEntries = _storageService.getAllHourEntries();
    _hourEntries.sort((a, b) => b.date.compareTo(a.date));

    // Update cached statistics for selected month
    _updateStatisticsForSelectedMonth();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addHourEntry(HourEntry entry) async {
    try {
      await _storageService.addHourEntry(entry);
      await loadHourEntries();
    } catch (e) {
      debugPrint('Error adding hour entry: $e');
      rethrow;
    }
  }

  Future<void> updateHourEntry(HourEntry entry) async {
    await _storageService.updateHourEntry(entry);
    await loadHourEntries();
  }

  Future<void> deleteHourEntry(String id) async {
    await _storageService.deleteHourEntry(id);
    await loadHourEntries();
  }
}
