import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Фото лежат в папке документов, а в базе хранится только имя файла: iOS при
/// обновлении приложения меняет путь к этой папке.
class PhotoStorage {
  const PhotoStorage._();

  static String? _directory;

  /// Вызывается при инициализации StorageService.
  static void init(String directory) => _directory = directory;

  /// Принимает и новое значение (имя файла), и старое (полный путь).
  static File resolve(String stored) {
    final directory = _directory;
    if (directory == null) return File(stored);
    final current = File(p.join(directory, p.basename(stored)));
    if (current.existsSync()) return current;
    final original = File(stored);
    return original.isAbsolute && original.existsSync() ? original : current;
  }

  /// Копирует выбранный файл в папку документов и возвращает имя для базы.
  static Future<String> save(
    String sourcePath, {
    required String prefix,
  }) async {
    final directory = _directory ??=
        (await getApplicationDocumentsDirectory()).path;
    final name =
        '${prefix}_${DateTime.now().millisecondsSinceEpoch}_'
        '${p.basename(sourcePath)}';
    await File(sourcePath).copy(p.join(directory, name));
    return name;
  }

  static void delete(Iterable<String> stored) {
    for (final value in stored) {
      try {
        final file = resolve(value);
        if (file.existsSync()) file.deleteSync();
      } catch (_) {
        // Оставшийся файл не мешает работе.
      }
    }
  }
}

/// Фото по значению из базы, с заглушкой, если файла нет.
class StoredPhoto extends StatelessWidget {
  final String stored;
  final double? width;
  final double? height;
  final BoxFit fit;

  const StoredPhoto(
    this.stored, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Image.file(
      PhotoStorage.resolve(stored),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => Container(
        width: width,
        height: height,
        color: colors.surfaceContainerHighest,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Icon(Icons.broken_image_outlined, color: colors.onSurfaceVariant),
              Text(
                'Фото не найдено',
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Миниатюра с необязательными «открыть» и «удалить».
class PhotoThumbnail extends StatelessWidget {
  final String stored;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const PhotoThumbnail(
    this.stored, {
    super.key,
    this.size = 100,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Semantics(
          label: onTap == null ? 'Фото' : 'Открыть фото',
          button: onTap != null,
          child: GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: StoredPhoto(stored, width: size, height: size),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Удалить фото',
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
              icon: const CircleAvatar(
                radius: 12,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 16, color: Colors.white),
              ),
              onPressed: onRemove,
            ),
          ),
      ],
    );
  }
}
