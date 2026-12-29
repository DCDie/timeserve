import 'dart:io';

import 'package:csv/csv.dart' show CsvEncoder;
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../providers/territories_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/content_width.dart';
import '../../widgets/empty_state.dart';
import 'add_territory_screen.dart';
import 'territory_detail_screen.dart';

class TerritoriesScreen extends StatefulWidget {
  const TerritoriesScreen({super.key});

  @override
  State<TerritoriesScreen> createState() => _TerritoriesScreenState();
}

class _TerritoriesScreenState extends State<TerritoriesScreen> {
  bool _isExporting = false;

  String _sanitizeFilePart(String value) {
    final normalized = value.trim().replaceAll(RegExp(r'\s+'), '_');
    final safe = normalized.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '');
    return safe.isEmpty ? 'territory' : safe;
  }

  Future<Territory?> _pickTerritoryForExport(
    List<Territory> territories,
  ) async {
    if (territories.length == 1) {
      return territories.first;
    }

    return showModalBottomSheet<Territory>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: territories.length,
          itemBuilder: (context, index) {
            final territory = territories[index];
            return ListTile(
              leading: const Icon(Icons.public),
              title: Text('Участок ${territory.fieldNumber}'),
              subtitle:
                  territory.postalCode != null &&
                      territory.postalCode!.trim().isNotEmpty
                  ? Text('Индекс: ${territory.postalCode}')
                  : null,
              onTap: () => Navigator.pop(context, territory),
            );
          },
        ),
      ),
    );
  }

  Future<void> _exportTerritoryData(Territory territory) async {
    if (_isExporting) return;
    setState(() {
      _isExporting = true;
    });

    try {
      final storage = context.read<StorageService>();
      final houses = storage.getHousesForTerritory(territory.id);

      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final safeFieldNumber = _sanitizeFilePart(territory.fieldNumber);
      final tempDir = await Directory.systemTemp.createTemp(
        'territory_${safeFieldNumber}_export_',
      );

      final territoriesRows = <List<String>>[
        ['id', 'field_number', 'postal_code', 'notes', 'photos_count'],
        [
          territory.id,
          territory.fieldNumber,
          territory.postalCode ?? '',
          territory.notes ?? '',
          territory.photoPaths.length.toString(),
        ],
      ];

      final housesRows = <List<String>>[
        [
          'id',
          'territory_id',
          'territory_field_number',
          'unit_type',
          'label',
          'notes',
          'language',
          'is_hard_refusal',
          'latitude',
          'longitude',
        ],
        ...houses.map(
          (house) => [
            house.id,
            house.territoryId,
            territory.fieldNumber,
            house.unitType.code,
            house.label,
            house.notes ?? '',
            house.language.code,
            house.isHardRefusal.toString(),
            house.latitude?.toString() ?? '',
            house.longitude?.toString() ?? '',
          ],
        ),
      ];

      final converter = const CsvEncoder();
      final territoriesCsvPath =
          '${tempDir.path}/territory_${safeFieldNumber}_$timestamp.csv';
      final housesCsvPath =
          '${tempDir.path}/territory_${safeFieldNumber}_houses_$timestamp.csv';

      await File(
        territoriesCsvPath,
      ).writeAsString(converter.convert(territoriesRows));
      await File(housesCsvPath).writeAsString(converter.convert(housesRows));

      final excel = Excel.createExcel();
      final territoriesSheet = excel['Territories'];
      final housesSheet = excel['Houses'];

      void appendRows(Sheet sheet, List<List<String>> rows) {
        for (final row in rows) {
          sheet.appendRow(row.map((value) => TextCellValue(value)).toList());
        }
      }

      appendRows(territoriesSheet, territoriesRows);
      appendRows(housesSheet, housesRows);

      final defaultSheet = excel.getDefaultSheet();
      if (defaultSheet != null &&
          defaultSheet != 'Territories' &&
          defaultSheet != 'Houses') {
        excel.delete(defaultSheet);
      }

      final xlsxPath =
          '${tempDir.path}/territory_${safeFieldNumber}_$timestamp.xlsx';
      final bytes = excel.encode();
      if (bytes == null) {
        throw Exception('Не удалось сформировать XLSX');
      }
      await File(xlsxPath).writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(territoriesCsvPath),
            XFile(housesCsvPath),
            XFile(xlsxPath),
          ],
          text: 'Экспорт участка ${territory.fieldNumber}',
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Экспорт участка ${territory.fieldNumber} подготовлен'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось экспортировать участок. Освободите место и повторите.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  Future<void> _exportFromToolbar() async {
    final territories = context.read<TerritoriesProvider>().territories;
    if (territories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Нет участков для экспорта')),
      );
      return;
    }
    final selectedTerritory = await _pickTerritoryForExport(territories);
    if (selectedTerritory == null) {
      return;
    }
    await _exportTerritoryData(selectedTerritory);
  }

  void _openAddTerritory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddTerritoryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Участки',
        actions: [
          IconButton(
            tooltip: 'Экспорт участка',
            icon: _isExporting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share),
            onPressed: _isExporting ? null : _exportFromToolbar,
          ),
          IconButton(
            tooltip: 'Добавить участок',
            icon: const Icon(Icons.add),
            onPressed: _openAddTerritory,
          ),
        ],
      ),
      body: ContentWidth(
        child: Consumer<TerritoriesProvider>(
          builder: (context, territoriesProvider, child) {
            if (territoriesProvider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (territoriesProvider.territories.isEmpty) {
              return EmptyState(
                icon: Icons.public,
                message: 'Нет участков',
                actionLabel: 'Добавить участок',
                onAction: _openAddTerritory,
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: territoriesProvider.territories.length,
              itemBuilder: (context, index) {
                final territory = territoriesProvider.territories[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.1),
                      child: Icon(
                        Icons.public,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    title: Text(
                      'Участок ${territory.fieldNumber}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle:
                        territory.postalCode != null &&
                            territory.postalCode!.isNotEmpty
                        ? Text('Индекс: ${territory.postalCode}')
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Экспорт участка',
                          icon: const Icon(Icons.ios_share),
                          onPressed: _isExporting
                              ? null
                              : () => _exportTerritoryData(territory),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              TerritoryDetailScreen(territory: territory),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddTerritory,
        tooltip: 'Добавить участок',
        child: const Icon(Icons.add),
      ),
    );
  }
}
