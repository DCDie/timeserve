import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/examinations_provider.dart';
import '../../providers/hours_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/territories_provider.dart';
import '../../providers/visits_provider.dart';
import '../../services/backup_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/row_group.dart';

/// Строки «Сохранить копию» и «Загрузить копию» в настройках.
class BackupSection extends StatefulWidget {
  const BackupSection({super.key});

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  BackupService get _service => BackupService(context.read<StorageService>());

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// null — не вышло, пользователю уже сказали.
  Future<T?> _busy<T>(String label, Future<T> Function() action) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const LoadingIndicator(),
              const SizedBox(width: 16),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
    navigator.push(route);
    String error;
    try {
      return await action();
    } on BackupException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('Backup error: $e');
      error = 'Что-то пошло не так. Попробуйте ещё раз.';
    } finally {
      navigator.removeRoute(route);
    }
    if (mounted) _say(error);
    return null;
  }

  Future<void> _save(BuildContext tile) async {
    // iPad показывает меню отправки у строки и без её рамки падает.
    final box = tile.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final service = _service;
    final made = await _busy('Сохраняем копию…', () async {
      final temp = await getTemporaryDirectory();
      // Прошлые копии не должны копиться в кэше.
      for (final old in temp.listSync().whereType<File>()) {
        final name = p.basename(old.path);
        if (name.startsWith('timeserve-') && name.endsWith('.zip')) {
          old.deleteSync();
        }
      }
      final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final path = p.join(temp.path, 'timeserve-$day.zip');
      final data = await service.create(path);
      return (path: path, data: data);
    });
    if (made == null || !mounted) return;
    final problems = [
      if (made.data.missingPhotos > 0)
        'Фото не попали в копию: ${made.data.missingPhotos}. Их файл не '
            'найден, не читается или слишком большой.',
      if (made.data.damagedValues > 0) _damagedText(made.data.damagedValues),
    ];
    if (problems.isNotEmpty) {
      // Окно, а не сообщение внизу: меню отправки его закрыло бы.
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Копия создана не полностью'),
          scrollable: true,
          content: Text(problems.join('\n\n')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Продолжить'),
            ),
          ],
        ),
      );
      if (!mounted) return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(made.path, mimeType: 'application/zip')],
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      debugPrint('Error sharing backup: $e');
      if (mounted) {
        _say('Не удалось открыть меню отправки. Попробуйте ещё раз.');
      }
    }
  }

  String _damagedText(int count) =>
      'Повреждённых значений часов или координат: $count. В копии часы '
      'записаны как 0, координаты пустыми. Проверьте эти записи.';

  Future<void> _pickAndLoad() async {
    try {
      // Любой тип: мессенджеры и облака отдают zip как угодно, а чужой файл
      // отсеет проверка. Плагин копирует выбранное в кэш по частям.
      final file = await FilePicker.pickFile();
      final path = file?.path;
      if (path != null && mounted) await _load(path);
    } catch (e) {
      debugPrint('Error opening backup: $e');
      if (mounted) {
        _say('Не удалось открыть файл. Проверьте, есть ли свободное место.');
      }
    } finally {
      // Только копии самого плагина: оригинал и копии «до загрузки» не здесь.
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (e) {
        debugPrint('Error clearing picked file: $e');
      }
    }
  }

  Future<void> _load(String path) async {
    final service = _service;
    final found = await _busy('Проверяем файл…', () => service.inspect(path));
    if (found == null || !mounted) return;
    if (await _confirm(found) != true || !mounted) return;
    final hours = context.read<HoursProvider>();
    final visits = context.read<VisitsProvider>();
    final territories = context.read<TerritoriesProvider>();
    final examinations = context.read<ExaminationsProvider>();
    final settings = context.read<SettingsProvider>();
    final done = await _busy('Загружаем записи…', () async {
      try {
        return await service.restore(path);
      } finally {
        // И после отката: списки должны показывать то, что лежит в базе.
        await hours.loadHourEntries();
        await visits.loadVisits();
        await territories.loadTerritories();
        await examinations.loadExaminations();
        settings.reload();
      }
    });
    if (done != null && mounted) {
      setState(() {});
      _say(
        done == 0
            ? 'Записи загружены'
            : 'Записи загружены. В копии прежних записей: '
                  '${_damagedText(done)}',
      );
    }
  }

  Future<bool?> _confirm(BackupData data) {
    final date = DateFormat('d MMMM yyyy, HH:mm', 'ru').format(data.createdAt);
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Заменить записи?'),
        scrollable: true,
        content: Text(
          'Копия от $date\n'
          'Записей часов: ${data.hourEntries.length}\n'
          'Посещений: ${data.visits.length}, '
          'разговоров: ${data.visitRecords.length}\n'
          'Участков: ${data.territories.length}, '
          'домов и квартир: ${data.houses.length}\n'
          'Фото: ${data.photos.length}'
          '${data.missingPhotos > 0 ? ' (не хватает ${data.missingPhotos})' : ''}'
          '\n\nЗаписи на этом телефоне будут заменены. Перед этим приложение '
          'само сохранит их копию. Вход в стенд и идущий таймер не изменятся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Заменить',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safety = _service.safetyCopies();
    return RowGroup(
      children: [
        Builder(
          builder: (tile) => ListTile(
            leading: const Icon(Icons.save_outlined),
            title: const Text('Сохранить копию записей'),
            subtitle: const Text(
              'Файл со всеми записями и фото, чтобы не потерять их вместе с '
              'телефоном. Вход в стенд и идущий таймер в него не входят.',
            ),
            onTap: () => _save(tile),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.upload_file_outlined),
          title: const Text('Загрузить копию'),
          subtitle: const Text('Заменить записи на этом телефоне из файла'),
          onTap: _pickAndLoad,
        ),
        if (safety.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Вернуть записи, что были до загрузки'),
            onTap: () => _load(safety.first.path),
          ),
      ],
    );
  }
}
