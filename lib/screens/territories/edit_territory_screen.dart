import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/territories_provider.dart';
import '../../models/territory.dart';
import '../../widgets/custom_app_bar.dart';
import '../../utils/photo_storage.dart';
import '../../widgets/content_width.dart';
import '../../widgets/unsaved_changes_guard.dart';
import 'form_with_save_button.dart';
import 'territory_common.dart';
import 'territory_detail_screen.dart';

class EditTerritoryScreen extends StatefulWidget {
  /// null — новый участок.
  final Territory? territory;

  const EditTerritoryScreen({super.key, this.territory});

  @override
  State<EditTerritoryScreen> createState() => _EditTerritoryScreenState();
}

class _EditTerritoryScreenState extends State<EditTerritoryScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _fieldNumberController;
  late TextEditingController _postalCodeController;
  late TextEditingController _notesController;
  late List<String> _photoPaths;

  @override
  void initState() {
    super.initState();
    _fieldNumberController = TextEditingController(
      text: widget.territory?.fieldNumber ?? '',
    );
    _postalCodeController = TextEditingController(
      text: widget.territory?.postalCode ?? '',
    );
    _notesController = TextEditingController(
      text: widget.territory?.notes ?? '',
    );
    _photoPaths = List<String>.from(_initialPhotos);
  }

  bool _saved = false;
  List<String> get _initialPhotos => widget.territory?.photoPaths ?? const [];

  bool get _isDirty =>
      _fieldNumberController.text != (widget.territory?.fieldNumber ?? '') ||
      _postalCodeController.text != (widget.territory?.postalCode ?? '') ||
      _notesController.text != (widget.territory?.notes ?? '') ||
      !listEquals(_photoPaths, _initialPhotos);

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

  Future<void> _showImageSourceDialog() async {
    final stored = await pickPhoto(context, 'territory');
    if (stored == null) return;
    if (!mounted) return PhotoStorage.delete([stored]);
    setState(() => _photoPaths.add(stored));
  }

  void _removePhoto(int index) {
    final photo = _photoPaths[index];
    // Уже сохранённые файлы удаляются только после сохранения формы.
    if (!_initialPhotos.contains(photo)) PhotoStorage.delete([photo]);
    setState(() => _photoPaths.removeAt(index));
  }

  /// Другой участок с этим номером. Уже существующий двойник не мешает
  /// править остальные поля, пока номер не меняют.
  Territory? get _twin {
    final number = _fieldNumberController.text.trim();
    // После сохранения в списке уже есть и сам этот участок.
    if (_saved || number == widget.territory?.fieldNumber.trim()) return null;
    return context.read<TerritoriesProvider>().territoryByNumber(
      number,
      exceptId: widget.territory?.id,
    );
  }

  Future<void> _save() async {
    if (_saved || !_formKey.currentState!.validate() || _twin != null) return;
    final old = widget.territory;
    final number = _fieldNumberController.text;
    final territory = Territory(
      id: old?.id,
      // Неизменённый номер остаётся как был записан.
      fieldNumber: number == old?.fieldNumber ? number : number.trim(),
      postalCode: _postalCodeController.text.isEmpty
          ? null
          : _postalCodeController.text,
      notes: _notesController.text.isEmpty ? null : _notesController.text,
      photoPaths: _photoPaths,
    );

    _saved = true;
    final removed = _initialPhotos
        .where((photo) => !_photoPaths.contains(photo))
        .toList();
    final provider = context.read<TerritoriesProvider>();
    old == null
        ? await provider.addTerritory(territory)
        : await provider.updateTerritory(territory);
    PhotoStorage.delete(removed);

    if (mounted) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(old == null ? 'Участок добавлен' : 'Участок обновлён'),
        ),
      );
    }
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    if (await deleteTerritoryWithConfirm(context, widget.territory!)) {
      // true: экран участка тоже нужно закрыть.
      navigator.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final twin = _twin;
    return UnsavedChangesGuard(
      listenables: [
        _fieldNumberController,
        _postalCodeController,
        _notesController,
      ],
      isDirty: () => _isDirty,
      child: Scaffold(
        appBar: CustomAppBar(
          title: widget.territory == null ? 'Участок' : 'Правка участка',
          leading: IconButton(
            tooltip: 'Назад',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.maybePop(context),
          ),
          actions: [
            if (widget.territory != null)
              PopupMenuButton<VoidCallback>(
                tooltip: 'Меню участка',
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _delete,
                    child: const Text('Удалить участок'),
                  ),
                ],
              ),
          ],
        ),
        body: ContentWidth(
          child: Form(
            key: _formKey,
            child: FormWithSaveButton(
              onSave: twin == null ? _save : null,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                // Не ListView: он не проверил бы поля, ушедшие за экран.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Field number
                    TextFormField(
                      controller: _fieldNumberController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Номер участка',
                        prefixIcon: const Icon(Icons.numbers),
                        errorText: twin == null
                            ? null
                            : 'Участок ${twin.fieldNumber} уже есть',
                        errorMaxLines: 3,
                      ),
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.text,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Введите номер участка';
                        }
                        return null;
                      },
                    ),
                    if (twin != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  TerritoryDetailScreen(territory: twin),
                            ),
                          ),
                          child: const Text('Открыть'),
                        ),
                      ),
                    const SizedBox(height: 16),

                    // Postal code
                    TextFormField(
                      controller: _postalCodeController,
                      decoration: InputDecoration(
                        labelText: 'Индекс',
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
                      'Фотографии',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text('Фото хранятся только на этом телефоне'),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _showImageSourceDialog,
                        icon: const Icon(Icons.add_photo_alternate),
                        label: const Text('Добавить фото'),
                      ),
                    ),
                    if (_photoPaths.isNotEmpty) ...[
                      const SizedBox(height: 8),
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
                    const SizedBox(height: 24),

                    // Notes section
                    Text(
                      'Примечание',
                      style: Theme.of(context).textTheme.titleMedium,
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
        ),
      ),
    );
  }
}
