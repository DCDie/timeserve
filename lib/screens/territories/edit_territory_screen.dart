import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../../providers/territories_provider.dart';
import '../../models/territory.dart';
import '../../widgets/custom_app_bar.dart';

class EditTerritoryScreen extends StatefulWidget {
  final Territory territory;

  const EditTerritoryScreen({super.key, required this.territory});

  @override
  State<EditTerritoryScreen> createState() => _EditTerritoryScreenState();
}

class _EditTerritoryScreenState extends State<EditTerritoryScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _fieldNumberController;
  late TextEditingController _postalCodeController;
  late TextEditingController _notesController;
  final ImagePicker _picker = ImagePicker();
  late List<String> _photoPaths;

  @override
  void initState() {
    super.initState();
    _fieldNumberController = TextEditingController(
      text: widget.territory.fieldNumber,
    );
    _postalCodeController = TextEditingController(
      text: widget.territory.postalCode ?? '',
    );
    _notesController = TextEditingController(
      text: widget.territory.notes ?? '',
    );
    _photoPaths = List<String>.from(widget.territory.photoPaths);
  }

  @override
  void dispose() {
    _fieldNumberController.dispose();
    _postalCodeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image != null) {
        // Copy image to app directory
        final Directory appDir = await getApplicationDocumentsDirectory();
        final String fileName = path.basename(image.path);
        final String timestamp = DateTime.now().millisecondsSinceEpoch
            .toString();
        final String newFileName = 'territory_${timestamp}_$fileName';
        final String newPath = path.join(appDir.path, newFileName);

        final File imageFile = File(image.path);
        await imageFile.copy(newPath);

        setState(() {
          _photoPaths.add(newPath);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка при загрузке изображения: $e')),
        );
      }
    }
  }

  Future<void> _showImageSourceDialog() async {
    if (!mounted) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Камера'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Галерея'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source != null) {
      await _pickImage(source);
    }
  }

  void _removePhoto(int index) {
    setState(() {
      final photoPath = _photoPaths[index];
      try {
        final file = File(photoPath);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (e) {
        // Ignore errors when deleting
      }
      _photoPaths.removeAt(index);
    });
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      // Delete old photos that are no longer in the list
      final oldPhotos = widget.territory.photoPaths;
      for (final oldPhoto in oldPhotos) {
        if (!_photoPaths.contains(oldPhoto)) {
          try {
            final file = File(oldPhoto);
            if (file.existsSync()) {
              await file.delete();
            }
          } catch (e) {
            // Ignore errors when deleting
          }
        }
      }

      final updatedTerritory = Territory(
        id: widget.territory.id,
        fieldNumber: _fieldNumberController.text,
        postalCode: _postalCodeController.text.isEmpty
            ? null
            : _postalCodeController.text,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        photoPaths: _photoPaths,
      );

      await context.read<TerritoriesProvider>().updateTerritory(
        updatedTerritory,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Участок успешно обновлен')),
        );
      }
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить участок?'),
        content: const Text(
          'Вы уверены, что хотите удалить этот участок? Дома и записи участка будут удалены, связанные посещения сохранятся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      // Delete all photos
      for (final photoPath in _photoPaths) {
        try {
          final file = File(photoPath);
          if (file.existsSync()) {
            await file.delete();
          }
        } catch (e) {
          // Ignore errors when deleting
        }
      }

      await context.read<TerritoriesProvider>().deleteTerritory(
        widget.territory.id,
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Участок удален')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Редактировать участок',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
          IconButton(icon: const Icon(Icons.check), onPressed: _save),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Field data section
            Text(
              'ДАННЫЕ УЧАСТКА',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),

            // Field number
            TextFormField(
              controller: _fieldNumberController,
              decoration: InputDecoration(
                labelText: 'Номер участка',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.numbers),
              ),
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.text,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Введите номер участка';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Postal code
            TextFormField(
              controller: _postalCodeController,
              decoration: InputDecoration(
                labelText: 'Почтовый индекс',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.location_on),
              ),
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.text,
            ),
            const SizedBox(height: 24),

            // Map area section
            Text(
              'ОБЛАСТЬ КАРТЫ',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Информация: фотографии никогда не хранятся на сервере, а только на вашем устройстве.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _showImageSourceDialog,
                    icon: const Icon(Icons.add_photo_alternate),
                    label: const Text('Добавить фото'),
                  ),
                  if (_photoPaths.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(_photoPaths.length, (index) {
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_photoPaths[index]),
                                width: 100,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.black.withValues(
                                  alpha: 0.6,
                                ),
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  iconSize: 16,
                                  icon: const Icon(
                                    Icons.close,
                                    color: Colors.white,
                                  ),
                                  onPressed: () => _removePhoto(index),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Notes section
            Text(
              'ПРИМЕЧАНИЕ',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),

            // Notes
            TextFormField(
              controller: _notesController,
              decoration: InputDecoration(
                labelText: 'Введите примечание',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                alignLabelWithHint: true,
              ),
              textInputAction: TextInputAction.newline,
              keyboardType: TextInputType.multiline,
              maxLines: 6,
            ),
          ],
        ),
      ),
    );
  }
}
