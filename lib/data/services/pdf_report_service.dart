import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/asset_status.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/warranty_utils.dart';
import '../models/asset.dart';

/// Generates an Asset Dossier Certificate PDF matching `ppgs-assetory.vercel.app`
/// (`frontend/src/components/reports/templates/IndividualAssetTemplate.jsx`).
class PdfReportService {
  const PdfReportService({
    this.webOrigin = 'https://ppgs-assetory.vercel.app',
    this.httpClient,
  });

  final String webOrigin;
  final http.Client? httpClient;

  static const PdfColor _royalBlue = PdfColor.fromInt(0xFF0B2299);
  static const PdfColor _blue900 = PdfColor.fromInt(0xFF1E3A8A);
  static const PdfColor _blue700 = PdfColor.fromInt(0xFF1D4ED8);
  static const PdfColor _blue200 = PdfColor.fromInt(0xFFBFDBFE);
  static const PdfColor _blue100 = PdfColor.fromInt(0xFFDBEAFE);
  static const PdfColor _blue50 = PdfColor.fromInt(0xFFEFF6FF);
  static const PdfColor _emerald800 = PdfColor.fromInt(0xFF065F46);
  static const PdfColor _slate900 = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _slate800 = PdfColor.fromInt(0xFF1E293B);
  static const PdfColor _slate700 = PdfColor.fromInt(0xFF334155);
  static const PdfColor _slate600 = PdfColor.fromInt(0xFF475569);
  static const PdfColor _slate500 = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _slate400 = PdfColor.fromInt(0xFF94A3B8);
  static const PdfColor _slate300 = PdfColor.fromInt(0xFFCBD5E1);
  static const PdfColor _slate200 = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _slate100 = PdfColor.fromInt(0xFFF1F5F9);
  static const PdfColor _slate50 = PdfColor.fromInt(0xFFF8FAFC);

  Future<pw.ThemeData?> _loadRobotoTheme() async {
    try {
      final regularData =
          await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
      final italicData =
          await rootBundle.load('assets/fonts/Roboto-Italic.ttf');
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(regularData),
        bold: pw.Font.ttf(boldData),
        italic: pw.Font.ttf(italicData),
        boldItalic: pw.Font.ttf(italicData),
      );
    } catch (_) {
      return null;
    }
  }

  Future<pw.ImageProvider?> _loadLccbLogo() async {
    try {
      final data = await rootBundle.load('assets/images/lccb-logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  Future<pw.ImageProvider?> _fetchAssetPhoto(String? rawUrl) async {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    if (trimmed.toLowerCase().startsWith('data:image/')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx > 0 && commaIdx + 1 < trimmed.length) {
        try {
          final bytes = base64Decode(trimmed.substring(commaIdx + 1));
          if (bytes.isNotEmpty) return pw.MemoryImage(bytes);
        } catch (_) {
          return null;
        }
      }
      return null;
    }

    if (trimmed.startsWith('/9j/') ||
        trimmed.startsWith('iVBOR') ||
        trimmed.startsWith('UklGR') ||
        trimmed.startsWith('R0lGOD')) {
      try {
        final bytes = base64Decode(trimmed);
        if (bytes.isNotEmpty) return pw.MemoryImage(bytes);
      } catch (_) {
        return null;
      }
    }

    Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) {
      final cleanOrigin = webOrigin.replaceAll(RegExp(r'/+$'), '');
      final normalized = trimmed
          .replaceFirst(RegExp(r'^/+'), '')
          .replaceFirst(RegExp(r'^(api/)?uploads/', caseSensitive: false), '');
      if (normalized.isEmpty) return null;
      uri = Uri.tryParse('$cleanOrigin/uploads/$normalized');
    }
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }

    final ownsClient = httpClient == null;
    final client = httpClient ?? http.Client();
    try {
      final response =
          await client.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return pw.MemoryImage(response.bodyBytes);
      }
    } catch (_) {
      // Fall back to placeholder smoothly on offline/CORS failures.
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
    return null;
  }

  DateTime? _parseToManila(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final ymdOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (ymdOnly != null) {
      return DateTime(
        int.parse(ymdOnly.group(1)!),
        int.parse(ymdOnly.group(2)!),
        int.parse(ymdOnly.group(3)!),
      );
    }

    var normalized = trimmed;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}:\d{2}')
            .hasMatch(normalized) &&
        !RegExp(r'([Zz]|[+-]\d{2}:?\d{2})$').hasMatch(normalized)) {
      normalized = '${normalized.replaceFirst(' ', 'T')}Z';
    }
    final parsed = DateTime.tryParse(normalized);
    if (parsed == null) return null;
    return parsed.toUtc().add(const Duration(hours: 8));
  }

  String _formatLongManilaDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final dt = _parseToManila(raw);
    if (dt == null) return raw.trim();
    return DateFormat('MMMM d, yyyy').format(dt);
  }

  String _formatManilaDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final dt = _parseToManila(raw);
    if (dt == null) return raw.trim();
    return DateFormat('MMM d, yyyy, hh:mm a').format(dt);
  }

  Future<Uint8List> buildAssetPdfBytes(Asset asset) async {
    final theme = await _loadRobotoTheme();
    final logoImage = await _loadLccbLogo();
    final assetPhoto = await _fetchAssetPhoto(asset.assetImage);

    final doc = pw.Document(theme: theme);
    final statusLabel = getAssetStatusLabel(asset.status);
    final statusColors = _statusPdfColors(asset.status);
    final acquisitionCost = formatPhpCurrency(asset.price);

    final warranty = evaluateWarranty(
      warrantyEndDate: asset.warrantyEndDate,
      warrantyMonths: asset.warrantyMonths,
      warrantyProvider: asset.warrantyProvider,
      dateDelivered: asset.dateDelivered,
      datePurchased: asset.datePurchased,
    );

    final manilaNow = DateTime.now().toUtc().add(const Duration(hours: 8));
    final generatedDate = DateFormat('MMMM d, yyyy').format(manilaNow);

    final cleanOrigin = webOrigin.replaceAll(RegExp(r'/+$'), '');
    final qrVerifyUrl =
        '$cleanOrigin/dashboard/assets?q=${Uri.encodeComponent(asset.displayCode)}&assetId=${asset.id}';

    final brandModelLine = [
      if (asset.brand != null && asset.brand!.trim().isNotEmpty)
        asset.brand!.trim(),
      if (asset.model != null && asset.model!.trim().isNotEmpty)
        asset.model!.trim(),
    ].join(' • ');

    final statusCondition = [
      statusLabel,
      if (asset.condition != null && asset.condition!.trim().isNotEmpty)
        '(${asset.condition!.trim()})',
    ].join(' ');

    final warrantySummary = warranty.endDateYmd != null
        ? '${warranty.label} (${warranty.endDateYmd})'
        : warranty.label;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 22, 26, 22),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 7),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _slate200, width: 0.75)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Assetory — LCCB PPGS Asset Registry System',
                style: const pw.TextStyle(color: _slate400, fontSize: 8),
              ),
              pw.Text(
                'Certificate Document • Reference: ${asset.displayCode}',
                style: const pw.TextStyle(color: _slate400, fontSize: 8),
              ),
              pw.Text(
                context.pagesCount > 1
                    ? 'Internal Use Only • Page ${context.pageNumber} of ${context.pagesCount}'
                    : 'Internal Use Only',
                style: const pw.TextStyle(color: _slate400, fontSize: 8),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Institutional Letterhead & Dossier Certificate Header
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _royalBlue, width: 1.8),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    if (logoImage != null) ...[
                      pw.Container(
                        width: 44,
                        height: 44,
                        child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                      ),
                      pw.SizedBox(width: 10),
                    ],
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'LA CONSOLACION COLLEGE BACOLOD',
                            style: pw.TextStyle(
                              color: _royalBlue,
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          pw.SizedBox(height: 1.5),
                          pw.Text(
                            'PHYSICAL PLANT AND GENERAL SERVICES (PPGS)',
                            style: pw.TextStyle(
                              color: _slate700,
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            'Property & Fixed Asset Custodianship Management Division',
                            style: const pw.TextStyle(
                              color: _slate500,
                              fontSize: 8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _blue50,
                            borderRadius: pw.BorderRadius.circular(3),
                            border: pw.Border.all(color: _blue200, width: 0.75),
                          ),
                          child: pw.Text(
                            'ASSET DOSSIER CERTIFICATE',
                            style: pw.TextStyle(
                              color: _royalBlue,
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.RichText(
                          text: pw.TextSpan(
                            style: const pw.TextStyle(
                              color: _slate500,
                              fontSize: 8,
                            ),
                            children: [
                              const pw.TextSpan(text: 'Generated: '),
                              pw.TextSpan(
                                text: generatedDate,
                                style: pw.TextStyle(
                                  color: _slate700,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Container(
                  padding: const pw.EdgeInsets.only(top: 7),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: _slate200, width: 0.75),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'INDIVIDUAL ASSET PROFILE & TECHNICAL DOSSIER',
                              style: pw.TextStyle(
                                color: _slate900,
                                fontSize: 9.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 1),
                            pw.Text(
                              'Complete specification, location history, and valuation record',
                              style: const pw.TextStyle(
                                color: _slate500,
                                fontSize: 8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: pw.BoxDecoration(
                          color: statusColors.background,
                          borderRadius: pw.BorderRadius.circular(3),
                          border: pw.Border.all(
                            color: statusColors.border,
                            width: 0.75,
                          ),
                        ),
                        child: pw.Text(
                          statusLabel,
                          style: pw.TextStyle(
                            color: statusColors.foreground,
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 11),

          // Top Asset Banner (Photo + Identity + QR Code Card)
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _slate50,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _slate300, width: 0.75),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 68,
                  height: 68,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(
                      color: _slate300,
                      width: 0.75,
                      style: assetPhoto != null
                          ? pw.BorderStyle.solid
                          : pw.BorderStyle.dashed,
                    ),
                  ),
                  child: assetPhoto != null
                      ? pw.ClipRRect(
                          horizontalRadius: 6,
                          verticalRadius: 6,
                          child: pw.Image(assetPhoto, fit: pw.BoxFit.cover),
                        )
                      : pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          children: [
                            pw.Text(
                              'Assetory',
                              style: pw.TextStyle(
                                color: _slate400,
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 1),
                            pw.Text(
                              'No Photo Attached',
                              textAlign: pw.TextAlign.center,
                              style: const pw.TextStyle(
                                color: _slate400,
                                fontSize: 7,
                              ),
                            ),
                          ],
                        ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PRIMARY ASSET NAME',
                        style: pw.TextStyle(
                          color: _slate400,
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        asset.displayName,
                        style: pw.TextStyle(
                          color: _slate900,
                          fontSize: 13.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: pw.BoxDecoration(
                              color: _blue100,
                              borderRadius: pw.BorderRadius.circular(3),
                              border: pw.Border.all(
                                color: _blue200,
                                width: 0.6,
                              ),
                            ),
                            child: pw.Text(
                              asset.displayCode,
                              style: pw.TextStyle(
                                color: _blue900,
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              borderRadius: pw.BorderRadius.circular(3),
                              border: pw.Border.all(
                                color: _slate300,
                                width: 0.6,
                              ),
                            ),
                            child: pw.Text(
                              asset.categoryName ?? 'General Category',
                              style: pw.TextStyle(
                                color: _slate700,
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 5),
                      pw.RichText(
                        text: pw.TextSpan(
                          style: const pw.TextStyle(
                            color: _slate600,
                            fontSize: 8.5,
                          ),
                          children: [
                            const pw.TextSpan(text: 'Brand/Model: '),
                            pw.TextSpan(
                              text: brandModelLine.isNotEmpty
                                  ? brandModelLine
                                  : 'Unspecified',
                              style: pw.TextStyle(
                                color: _slate800,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: _slate300, width: 1.2),
                  ),
                  child: pw.Column(
                    children: [
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: qrVerifyUrl,
                        width: 68,
                        height: 68,
                        color: _slate900,
                        drawText: false,
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        asset.displayCode,
                        style: pw.TextStyle(
                          color: _blue700,
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Scan for Mobile & Audit',
                        style: const pw.TextStyle(
                          color: _slate400,
                          fontSize: 7,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (asset.exceedsReplacementThreshold) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(9),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFFEF2F2),
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(
                  color: const PdfColor.fromInt(0xFFFCA5A5),
                  width: 0.75,
                ),
              ),
              child: pw.Text(
                'REPLACEMENT THRESHOLD ALERT: Cumulative repair cost (${formatPhpCurrency(asset.cumulativeRepairCost)}) has reached >=30% of unit valuation ($acquisitionCost).',
                style: pw.TextStyle(
                  color: const PdfColor.fromInt(0xFF991B1B),
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],

          pw.SizedBox(height: 11),
          // Side-by-side Section 01 & Section 02 cards matching IndividualAssetTemplate.jsx
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: _buildGridSectionCard(
                  title: 'BASIC IDENTIFICATION',
                  sectionTag: 'Section 01',
                  rows: [
                    [
                      _GridField(
                        label: 'ASSET CODE',
                        value: asset.displayCode,
                        bold: true,
                      ),
                      _GridField(
                        label: 'SERIAL NUMBER',
                        value: asset.serialNumber ?? '—',
                      ),
                    ],
                    [
                      _GridField(
                        label: 'CATEGORY',
                        value: asset.categoryName ?? '—',
                      ),
                      _GridField(
                        label: 'STATUS / CONDITION',
                        value: statusCondition,
                      ),
                    ],
                    [
                      _GridField(
                        label: 'BRAND',
                        value: asset.brand ?? '—',
                      ),
                      _GridField(
                        label: 'MODEL',
                        value: asset.model ?? '—',
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _buildGridSectionCard(
                  title: 'LOCATION & CUSTODIANSHIP',
                  sectionTag: 'Section 02',
                  rows: [
                    [
                      _GridField(
                        label: 'BUILDING',
                        value: asset.buildingShortcut ??
                            asset.buildingName ??
                            '—',
                      ),
                      _GridField(
                        label: 'FLOOR LEVEL',
                        value: asset.floorName ?? '—',
                      ),
                    ],
                    [
                      _GridField(
                        label: 'ROOM',
                        value: asset.roomName ?? '—',
                        valueColor: _blue900,
                        bold: true,
                      ),
                      _GridField(
                        label: 'ROOM CODE',
                        value: asset.roomCode ?? '—',
                      ),
                    ],
                    [
                      _GridField(
                        label: 'ENCODED BY',
                        value: asset.encodedByName ?? 'System',
                      ),
                      _GridField(
                        label: 'DATE REGISTERED',
                        value: _formatLongManilaDate(asset.createdAt),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 10),
          // Full-width Section 03 card (no Quantity / Total Valuation multiplier)
          _buildProcurementSectionCard(
            acquisitionCost: acquisitionCost,
            datePurchased: _formatLongManilaDate(asset.datePurchased),
            supplier: asset.supplierName ?? '—',
            warrantySummary: warrantySummary,
            description: asset.description,
          ),

          if (asset.specifications.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(11),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _slate300, width: 0.75),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.only(bottom: 5),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: _slate200, width: 0.75),
                      ),
                    ),
                    child: pw.Text(
                      'TECHNICAL SPECIFICATIONS & DETAILS',
                      style: pw.TextStyle(
                        color: _royalBlue,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 7),
                  pw.Table(
                    border: pw.TableBorder.all(color: _slate200, width: 0.75),
                    columnWidths: const {
                      0: pw.FlexColumnWidth(1),
                      1: pw.FlexColumnWidth(2),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: _slate100),
                        children: [
                          _tableHeaderCell('Specification Name'),
                          _tableHeaderCell('Specification Value'),
                        ],
                      ),
                      for (final spec in asset.specifications)
                        pw.TableRow(
                          children: [
                            _tableCell(spec.name, bold: true, color: _slate700),
                            _tableCell(spec.value, color: _slate900),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          if (asset.movementHistory.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(11),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _slate300, width: 0.75),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.only(bottom: 5),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: _slate200, width: 0.75),
                      ),
                    ),
                    child: pw.Text(
                      'TRANSFER & MOVEMENT AUDIT TRAIL (${asset.movementHistory.length} ${asset.movementHistory.length == 1 ? 'Log' : 'Logs'})',
                      style: pw.TextStyle(
                        color: _royalBlue,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 7),
                  pw.Table(
                    border: pw.TableBorder.all(color: _slate200, width: 0.75),
                    columnWidths: const {
                      0: pw.FlexColumnWidth(1.8),
                      1: pw.FlexColumnWidth(1.2),
                      2: pw.FlexColumnWidth(1.6),
                      3: pw.FlexColumnWidth(1.6),
                      4: pw.FlexColumnWidth(1.3),
                      5: pw.FlexColumnWidth(1.5),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: _slate100),
                        children: [
                          _tableHeaderCell('Date & Time'),
                          _tableHeaderCell('Action'),
                          _tableHeaderCell('Previous Location'),
                          _tableHeaderCell('New Location'),
                          _tableHeaderCell('Handled By'),
                          _tableHeaderCell('Notes'),
                        ],
                      ),
                      for (final m in asset.movementHistory)
                        pw.TableRow(
                          children: [
                            _tableCell(
                              _formatManilaDateTime(m.date),
                              color: _slate600,
                            ),
                            _tableCell(
                              m.movementType ?? 'Transfer',
                              bold: true,
                              color: _slate800,
                            ),
                            _tableCell(
                              m.fromLocation ?? '—',
                              color: _slate600,
                            ),
                            _tableCell(
                              m.toLocation ?? '—',
                              bold: true,
                              color: _blue900,
                            ),
                            _tableCell(
                              m.performedBy ?? 'Staff',
                              color: _slate700,
                            ),
                            _tableCell(
                              m.notes ?? '—',
                              color: _slate500,
                              italic: true,
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          pw.SizedBox(height: 16),
          // Institutional Attestation & Signatories Block (atomic Container)
          pw.Container(
            padding: const pw.EdgeInsets.only(top: 10),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: _slate200, width: 0.75),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'INSTITUTIONAL ATTESTATION & CUSTODIANSHIP ACKNOWLEDGEMENT',
                  style: pw.TextStyle(
                    color: _slate500,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    _signatoryColumn(
                      caption: 'Prepared / Documented by:',
                      name: 'PPGS Property Clerk',
                      role: 'Asset Documentation Officer',
                    ),
                    pw.SizedBox(width: 18),
                    _signatoryColumn(
                      caption: 'Received / Custodian:',
                      name: 'Area Custodian / Supervisor',
                      role: 'Designated Custodian',
                    ),
                    pw.SizedBox(width: 18),
                    _signatoryColumn(
                      caption: 'Approved & Verified by:',
                      name: 'Engr. Property Custodian',
                      role: 'PPGS Director / Head',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<void> shareOrPrintAssetPdf(Asset asset) async {
    final bytes = await buildAssetPdfBytes(asset);
    final safeCode =
        (asset.assetCode ?? 'asset-${asset.id}').replaceAll(RegExp(r'\s+'), '_');
    await Printing.sharePdf(
      bytes: bytes,
      filename: '$safeCode-dossier.pdf',
    );
  }

  pw.Widget _buildGridSectionCard({
    required String title,
    required String sectionTag,
    required List<List<_GridField>> rows,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _slate300, width: 0.75),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 5),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _slate200, width: 0.75),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    color: _royalBlue,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                pw.Text(
                  sectionTag,
                  style: const pw.TextStyle(color: _slate400, fontSize: 8),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 7),
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) pw.SizedBox(height: 7),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                for (var c = 0; c < rows[r].length; c++) ...[
                  if (c > 0) pw.SizedBox(width: 8),
                  pw.Expanded(child: _gridFieldWidget(rows[r][c])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildProcurementSectionCard({
    required String acquisitionCost,
    required String datePurchased,
    required String supplier,
    required String warrantySummary,
    String? description,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _slate300, width: 0.75),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 5),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _slate200, width: 0.75),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'PROCUREMENT & FINANCIAL VALUATION',
                  style: pw.TextStyle(
                    color: _royalBlue,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                pw.Text(
                  'Section 03',
                  style: const pw.TextStyle(color: _slate400, fontSize: 8),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: _gridFieldWidget(
                  _GridField(
                    label: 'ACQUISITION COST / PRICE',
                    value: acquisitionCost,
                    valueColor: _emerald800,
                    bold: true,
                    fontSize: 10,
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _gridFieldWidget(
                  _GridField(
                    label: 'DATE PURCHASED',
                    value: datePurchased,
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _gridFieldWidget(
                  _GridField(
                    label: 'SUPPLIER / VENDOR',
                    value: supplier,
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _gridFieldWidget(
                  _GridField(
                    label: 'WARRANTY STATUS',
                    value: warrantySummary,
                  ),
                ),
              ),
            ],
          ),
          if (description != null && description.trim().isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.only(top: 6),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: _slate200, width: 0.5),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'DESCRIPTION',
                    style: pw.TextStyle(
                      color: _slate500,
                      fontSize: 7.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    description.trim(),
                    style: const pw.TextStyle(color: _slate800, fontSize: 8.5),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _gridFieldWidget(_GridField field) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          field.label,
          style: pw.TextStyle(
            color: _slate500,
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          field.value,
          style: pw.TextStyle(
            color: field.valueColor ?? _slate900,
            fontSize: field.fontSize ?? 8.5,
            fontWeight: field.bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  pw.Widget _signatoryColumn({
    required String caption,
    required String name,
    required String role,
  }) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            caption,
            style: const pw.TextStyle(color: _slate500, fontSize: 8),
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 3),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _slate700, width: 0.75),
              ),
            ),
            child: pw.Text(
              name,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                color: _slate900,
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            role,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(color: _slate500, fontSize: 7.5),
          ),
          pw.Text(
            'Date: _______________',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(color: _slate400, fontSize: 7.5),
          ),
        ],
      ),
    );
  }

  pw.Widget _tableHeaderCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            color: _slate700,
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );

  pw.Widget _tableCell(
    String text, {
    PdfColor color = _slate900,
    bool bold = false,
    bool italic = false,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            color: color,
            fontSize: 8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
          ),
        ),
      );

  _StatusPdfColors _statusPdfColors(String? status) {
    switch (normalizeAssetStatusKey(status)) {
      case 'in_use':
      case 'in_stock':
        return const _StatusPdfColors(
          background: PdfColor.fromInt(0xFFD1FAE5),
          border: PdfColor.fromInt(0xFFA7F3D0),
          foreground: PdfColor.fromInt(0xFF023E2B),
        );
      case 'under_maintenance':
      case 'maintenance':
        return const _StatusPdfColors(
          background: PdfColor.fromInt(0xFFFEF9C3),
          border: PdfColor.fromInt(0xFFFDE047),
          foreground: PdfColor.fromInt(0xFF5C2B09),
        );
      case 'retired':
        return const _StatusPdfColors(
          background: PdfColor.fromInt(0xFFFFE4E6),
          border: PdfColor.fromInt(0xFFFECDD3),
          foreground: PdfColor.fromInt(0xFF781528),
        );
      case 'ordered':
      case 'on_delivery':
      default:
        return const _StatusPdfColors(
          background: PdfColor.fromInt(0xFFE0F2FE),
          border: PdfColor.fromInt(0xFFBAE6FD),
          foreground: PdfColor.fromInt(0xFF0C3D6A),
        );
    }
  }
}

class _GridField {
  const _GridField({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
    this.fontSize,
  });

  final String label;
  final String value;
  final PdfColor? valueColor;
  final bool bold;
  final double? fontSize;
}

class _StatusPdfColors {
  const _StatusPdfColors({
    required this.background,
    required this.border,
    required this.foreground,
  });

  final PdfColor background;
  final PdfColor border;
  final PdfColor foreground;
}
