import 'dart:io';

import 'package:csv/csv.dart' show CsvEncoder;
import 'package:excel/excel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/territory.dart';
import '../../models/territory_house.dart';
import '../../services/storage_service.dart';

bool _isExporting = false;

String _sanitizeFilePart(String value) {
  final normalized = value.trim().replaceAll(RegExp(r'\s+'), '_');
  final safe = normalized.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '');
  return safe.isEmpty ? 'territory' : safe;
}

/// CSV и XLSX участка с домами — в меню «Поделиться».
Future<void> exportTerritory(BuildContext context, Territory territory) async {
  if (_isExporting) return;
  _isExporting = true;
  final messenger = ScaffoldMessenger.of(context);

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

    messenger.showSnackBar(
      SnackBar(
        content: Text('Экспорт участка ${territory.fieldNumber} подготовлен'),
      ),
    );
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Не удалось экспортировать участок. Освободите место и повторите.',
        ),
      ),
    );
  } finally {
    _isExporting = false;
  }
}
