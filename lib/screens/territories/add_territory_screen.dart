import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

import '../../providers/territories_provider.dart';
import '../../models/territory.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/photo_storage.dart';
import '../../utils/status_colors.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';

class AddTerritoryScreen extends StatefulWidget {
  const AddTerritoryScreen({super.key});

  @override
  State<AddTerritoryScreen> createState() => _AddTerritoryScreenState();
}

class _AddTerritoryScreenState extends State<AddTerritoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fieldNumberController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<String> _photoPaths = [];

  bool _saved = false;
  static const List<String> _initialPhotos = [];

  bool get _isDirty =>
      _fieldNumberController.text.isNotEmpty ||
      _postalCodeController.text.isNotEmpty ||
      _notesController.text.isNotEmpty ||
      _photoPaths.isNotEmpty;

  @override
  void dispose() {
    // Фото, выбранные в этой форме, но не сохранённые.
    if (!_saved) {
      PhotoStorage.delete(
        _photoPaths.where((photo) => !_initialPhotos.contains(photo)),
      );
    }
    _fieldNumberController.dispose();
    _postalCodeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image != null) {
        final stored = await PhotoStorage.save(image.path, prefix: 'territory');
        if (!mounted) {
          PhotoStorage.delete([stored]);
          return;
        }
        setState(() {
          _photoPaths.add(stored);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Не удалось добавить фото. Разрешите доступ в настройках и повторите.',
            ),
          ),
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
    final photo = _photoPaths[index];
    // Уже сохранённые файлы удаляются только после сохранения формы.
    if (!_initialPhotos.contains(photo)) PhotoStorage.delete([photo]);
    setState(() => _photoPaths.removeAt(index));
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      final territory = Territory(
        fieldNumber: _fieldNumberController.text,
        postalCode: _postalCodeController.text.isEmpty
            ? null
            : _postalCodeController.text,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        photoPaths: _photoPaths,
      );

      _saved = true;
      await context.read<TerritoriesProvider>().addTerritory(territory);
      
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Участок добавлен')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      listenables: [
        _fieldNumberController,
        _postalCodeController,
        _notesController,
      ],
      isDirty: () => _isDirty,
      child: Scaffold(
        appBar: CustomAppBar(
          title: 'Добавить участок',
          leading: IconButton(
            tooltip: 'Назад',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.maybePop(context),
          ),
          actions: [
            IconButton(
              tooltip: 'Сохранить',
              icon: const Icon(Icons.check),
              onPressed: _save,
            ),
          ],
        ),
        body: ContentWidth(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Field data section
                Text(
                  'ДАННЫЕ УЧАСТКА',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.mutedText,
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

                // Photos section
                Text(
                  'ФОТОГРАФИИ',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.mutedText,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.fieldFill,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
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
                            return PhotoThumbnail(
                              _photoPaths[index],
                              onRemove: () => _removePhoto(index),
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
                    color: Theme.of(context).colorScheme.mutedText,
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
        ),
      ),
    );
  }
}

