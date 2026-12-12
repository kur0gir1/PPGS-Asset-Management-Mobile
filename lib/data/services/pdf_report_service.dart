import 'dart:async';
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
  static const PdfColor _indigoTint = PdfColor.fromInt(0xFFEFF4FF);
  static const PdfColor _slate900 = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _slate700 = PdfColor.fromInt(0xFF334155);
  static const PdfColor _slate600 = PdfColor.fromInt(0xFF475569);
  static const PdfColor _slate400 = PdfColor.fromInt(0xFF94A3B8);
  static const PdfColor _slate200 = PdfColor.fromInt(0xFFE2E8F0);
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
    final uri = Uri.tryParse(trimmed);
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

  String _formatManilaDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw.trim();
    final manila = parsed.toUtc().add(const Duration(hours: 8));
    return DateFormat('MMM d, yyyy').format(manila);
  }

  Future<Uint8List> buildAssetPdfBytes(Asset asset) async {
    final theme = await _loadRobotoTheme();
    final logoImage = await _loadLccbLogo();
    final assetPhoto = await _fetchAssetPhoto(asset.assetImage);

    final doc = pw.Document(theme: theme);
    final statusLabel = getAssetStatusLabel(asset.status);
    final statusColor = _statusColor(asset.status);
    final qty = (asset.quantity != null && asset.quantity! > 0)
        ? asset.quantity!
        : 1;
    final unitPrice = asset.price != null ? formatPhpCurrency(asset.price) : '—';
    final totalValue = asset.price != null
        ? formatPhpCurrency(asset.price! * qty)
        : '—';

    final warranty = evaluateWarranty(
      warrantyEndDate: asset.warrantyEndDate,
      warrantyMonths: asset.warrantyMonths,
      warrantyProvider: asset.warrantyProvider,
      dateDelivered: asset.dateDelivered,
      datePurchased: asset.datePurchased,
    );

    final manilaNow = DateTime.now().toUtc().add(const Duration(hours: 8));
    final generatedStamp =
        '${DateFormat('MMM d, yyyy · h:mm a').format(manilaNow)} PHT';

    final cleanOrigin = webOrigin.replaceAll(RegExp(r'/+$'), '');
    final qrVerifyUrl =
        '$cleanOrigin/dashboard/assets?q=${Uri.encodeComponent(asset.displayCode)}&assetId=${asset.id}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 26),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _slate200, width: 0.75)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Official PPGS Assetory Dossier • ppgs-assetory.vercel.app',
                style: const pw.TextStyle(color: _slate600, fontSize: 8.5),
              ),
              pw.Text(
                '${asset.displayCode}  |  Page ${context.pageNumber} of ${context.pagesCount}',
                style: pw.TextStyle(
                  color: _slate600,
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Institutional Letterhead & Dossier Certificate Header
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: _slate200, width: 1),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (logoImage != null) ...[
                  pw.Container(
                    width: 46,
                    height: 46,
                    padding: const pw.EdgeInsets.all(2),
                    child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                  ),
                  pw.SizedBox(width: 12),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'LA CONSOLACION COLLEGE BACOLOD',
                        style: pw.TextStyle(
                          color: _royalBlue,
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'PHYSICAL PLANT & GENERAL SERVICES (PPGS)',
                        style: pw.TextStyle(
                          color: _slate700,
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        'ASSET DOSSIER CERTIFICATE',
                        style: pw.TextStyle(
                          color: _slate900,
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: pw.BoxDecoration(
                        color: statusColor,
                        borderRadius: pw.BorderRadius.circular(999),
                      ),
                      child: pw.Text(
                        statusLabel.toUpperCase(),
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      'Generated: $generatedStamp',
                      style: const pw.TextStyle(color: _slate600, fontSize: 8),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Top Asset Banner (Photo + Identity + Scannable QR Verification)
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _slate50,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: _slate200, width: 1),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 78,
                  height: 78,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: _slate200),
                  ),
                  child: assetPhoto != null
                      ? pw.ClipRRect(
                          horizontalRadius: 8,
                          verticalRadius: 8,
                          child: pw.Image(assetPhoto, fit: pw.BoxFit.cover),
                        )
                      : pw.Center(
                          child: pw.Text(
                            'No Photo\nAvailable',
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(
                              color: _slate400,
                              fontSize: 8,
                            ),
                          ),
                        ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: pw.BoxDecoration(
                          color: _indigoTint,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: _royalBlue, width: 0.5),
                        ),
                        child: pw.Text(
                          asset.displayCode,
                          style: pw.TextStyle(
                            color: _royalBlue,
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        asset.displayName,
                        style: pw.TextStyle(
                          color: _slate900,
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        [
                          if (asset.categoryName != null) asset.categoryName!,
                          if (asset.brand != null) asset.brand!,
                          if (asset.model != null) asset.model!,
                        ].join(' • '),
                        style: const pw.TextStyle(color: _slate700, fontSize: 9.5),
                      ),
                      if (asset.serialNumber != null) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Serial No.: ${asset.serialNumber}',
                          style: const pw.TextStyle(
                            color: _slate600,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Column(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.all(5),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: pw.BorderRadius.circular(6),
                        border: pw.Border.all(color: _slate200),
                      ),
                      child: pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: qrVerifyUrl,
                        width: 62,
                        height: 62,
                        color: _slate900,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Scan to verify live record',
                      style: const pw.TextStyle(color: _slate600, fontSize: 7.5),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (asset.exceedsReplacementThreshold) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFFEF2F2),
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(
                  color: const PdfColor.fromInt(0xFFFCA5A5),
                ),
              ),
              child: pw.Text(
                'REPLACEMENT THRESHOLD ALERT: Cumulative repair cost (${formatPhpCurrency(asset.cumulativeRepairCost)}) has reached >=30% of unit valuation ($unitPrice).',
                style: pw.TextStyle(
                  color: const PdfColor.fromInt(0xFF991B1B),
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],

          pw.SizedBox(height: 12),
          _sectionCard(
            '01 — IDENTIFICATION & CLASSIFICATION',
            [
              ('Asset Code', asset.displayCode),
              ('Record ID', '#${asset.id}'),
              ('Asset Name', asset.displayName),
              ('Category', asset.categoryName ?? '—'),
              if (asset.subcategory != null) ('Subcategory', asset.subcategory!),
              ('Brand', asset.brand ?? '—'),
              if (asset.model != null) ('Model', asset.model!),
              ('Serial Number', asset.serialNumber ?? '—'),
              if (asset.condition != null) ('Condition', asset.condition!),
              ('Quantity', '$qty'),
            ],
            description: asset.description,
          ),

          pw.SizedBox(height: 10),
          _sectionCard(
            '02 — LOCATION & CUSTODIANSHIP',
            [
              (
                'Building',
                [
                  asset.buildingName,
                  if (asset.buildingShortcut != null)
                    '(${asset.buildingShortcut})',
                ].whereType<String>().join(' ').trim().isEmpty
                    ? '—'
                    : [
                        asset.buildingName,
                        if (asset.buildingShortcut != null)
                          '(${asset.buildingShortcut})',
                      ].whereType<String>().join(' ').trim(),
              ),
              ('Floor', asset.floorName ?? '—'),
              (
                'Room',
                [
                  asset.roomName,
                  if (asset.roomCode != null) '(${asset.roomCode})',
                ].whereType<String>().join(' ').trim().isEmpty
                    ? '—'
                    : [
                        asset.roomName,
                        if (asset.roomCode != null) '(${asset.roomCode})',
                      ].whereType<String>().join(' ').trim(),
              ),
              ('Full Location', asset.displayLocation),
              if (asset.encodedByName != null)
                ('Encoded By', asset.encodedByName!),
              if (asset.createdAt != null)
                ('Record Created', _formatManilaDate(asset.createdAt)),
            ],
          ),

          pw.SizedBox(height: 10),
          _sectionCard(
            '03 — ACQUISITION, FINANCIAL & WARRANTY',
            [
              ('Unit Price', unitPrice),
              ('Total Valuation', totalValue),
              ('Supplier', asset.supplierName ?? '—'),
              ('Date Purchased', _formatManilaDate(asset.datePurchased)),
              ('Date Delivered', _formatManilaDate(asset.dateDelivered)),
              (
                'Warranty Status',
                warranty.endDateYmd != null
                    ? '${warranty.label} (Ends ${warranty.endDateYmd})'
                    : warranty.label,
              ),
              if (asset.warrantyProvider != null)
                ('Warranty Provider', asset.warrantyProvider!),
              if (asset.cumulativeRepairCost > 0)
                (
                  'Cumulative Repairs',
                  formatPhpCurrency(asset.cumulativeRepairCost),
                ),
            ],
          ),

          if (asset.specifications.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              '04 — TECHNICAL SPECIFICATIONS',
              style: pw.TextStyle(
                color: _royalBlue,
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 0.6,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Table(
              border: pw.TableBorder.all(color: _slate200, width: 0.75),
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(3),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _slate50),
                  children: [
                    _tableHeaderCell('Specification'),
                    _tableHeaderCell('Value'),
                  ],
                ),
                for (final spec in asset.specifications)
                  pw.TableRow(
                    children: [
                      _tableCell(spec.name),
                      _tableCell(spec.value),
                    ],
                  ),
              ],
            ),
          ],

          pw.SizedBox(height: 10),
          pw.Text(
            '05 — TRANSFER & MOVEMENT AUDIT TRAIL',
            style: pw.TextStyle(
              color: _royalBlue,
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
          pw.SizedBox(height: 5),
          if (asset.movementHistory.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _slate50,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _slate200, width: 0.75),
              ),
              child: pw.Text(
                'No recorded transfers or movements.',
                style: const pw.TextStyle(color: _slate600, fontSize: 9.5),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: _slate200, width: 0.75),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.5),
                1: pw.FlexColumnWidth(1.5),
                2: pw.FlexColumnWidth(2.6),
                3: pw.FlexColumnWidth(2.4),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _slate50),
                  children: [
                    _tableHeaderCell('Date'),
                    _tableHeaderCell('Type'),
                    _tableHeaderCell('From -> To'),
                    _tableHeaderCell('Notes / By'),
                  ],
                ),
                for (final m in asset.movementHistory)
                  pw.TableRow(
                    children: [
                      _tableCell(_formatManilaDate(m.date)),
                      _tableCell(m.movementType ?? 'Transfer'),
                      _tableCell(
                        '${m.fromLocation ?? '—'} -> ${m.toLocation ?? '—'}',
                      ),
                      _tableCell(
                        [
                          if (m.notes != null) m.notes!,
                          if (m.performedBy != null) 'By: ${m.performedBy}',
                        ].join(' • ').trim().isEmpty
                            ? '—'
                            : [
                                if (m.notes != null) m.notes!,
                                if (m.performedBy != null)
                                  'By: ${m.performedBy}',
                              ].join(' • '),
                      ),
                    ],
                  ),
              ],
            ),

          pw.SizedBox(height: 22),
          // 3-Column Signatories Block
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              _signatoryColumn('Prepared By', 'PPGS Inventory Personnel'),
              pw.SizedBox(width: 16),
              _signatoryColumn('Verified By (PPGS Head)', 'PPGS Department Head'),
              pw.SizedBox(width: 16),
              _signatoryColumn('Noted By / Custodian', 'Room / Office Custodian'),
            ],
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

  pw.Widget _signatoryColumn(String title, String subtitle) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(height: 18),
          pw.Container(
            height: 0.75,
            color: _slate400,
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            title,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              color: _slate900,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.Text(
            subtitle,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(color: _slate600, fontSize: 7.5),
          ),
        ],
      ),
    );
  }

  pw.Widget _sectionCard(
    String title,
    List<(String, String)> rows, {
    String? description,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _slate200, width: 0.75),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              color: _royalBlue,
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
          pw.SizedBox(height: 6),
          ...rows.map(
            (row) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: _slate200, width: 0.5),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    row.$1,
                    style: const pw.TextStyle(color: _slate600, fontSize: 9.5),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Text(
                      row.$2,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        color: _slate900,
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (description != null && description.trim().isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'Description',
              style: pw.TextStyle(
                color: _slate600,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              description.trim(),
              style: const pw.TextStyle(color: _slate900, fontSize: 9.5),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _tableHeaderCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            color: _slate700,
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );

  pw.Widget _tableCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(
          text,
          style: const pw.TextStyle(color: _slate900, fontSize: 8.5),
        ),
      );

  PdfColor _statusColor(String? status) {
    switch (normalizeAssetStatusKey(status)) {
      case 'in_use':
      case 'in_stock':
        return const PdfColor.fromInt(0xFF047857);
      case 'ordered':
      case 'on_delivery':
        return const PdfColor.fromInt(0xFF0284C7);
      case 'under_maintenance':
        return const PdfColor.fromInt(0xFFB45309);
      case 'retired':
        return const PdfColor.fromInt(0xFF991B1B);
      default:
        return const PdfColor.fromInt(0xFF475569);
    }
  }
}
