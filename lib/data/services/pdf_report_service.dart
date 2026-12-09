import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/asset_status.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/warranty_utils.dart';
import '../models/asset.dart';

/// Generates `.report-paper` (always pure white background with high-contrast
/// dark ink and `#0B2299` institutional header) PDF reports matching web & mobile.
class PdfReportService {
  const PdfReportService();

  static const PdfColor _royalBlue = PdfColor.fromInt(0xFF0B2299);
  static const PdfColor _slate900 = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _slate600 = PdfColor.fromInt(0xFF475569);
  static const PdfColor _slate200 = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _slate50 = PdfColor.fromInt(0xFFF8FAFC);

  Future<Uint8List> buildAssetPdfBytes(Asset asset) async {
    final doc = pw.Document();
    final statusLabel = getAssetStatusLabel(asset.status);
    final statusColor = _statusColor(asset.status);
    final priceText = asset.price != null ? formatPhpCurrency(asset.price) : '—';
    final warranty = evaluateWarranty(
      warrantyEndDate: asset.warrantyEndDate,
      warrantyMonths: asset.warrantyMonths,
      warrantyProvider: asset.warrantyProvider,
      dateDelivered: asset.dateDelivered,
      datePurchased: asset.datePurchased,
    );
    final manilaNow = DateTime.now().toUtc().add(const Duration(hours: 8));
    final generatedStamp =
        '${DateFormat('MMM d, yyyy h:mm a').format(manilaNow)} PHT';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          // Institutional Header Card
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              color: _royalBlue,
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'PPGS ASSET MANAGEMENT SYSTEM • LCCB',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                    letterSpacing: 1.5,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  asset.displayName,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Asset Code: ${asset.assetCode ?? '—'}   |   ID: #${asset.id}',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: statusColor,
                    borderRadius: pw.BorderRadius.circular(12),
                  ),
                  child: pw.Text(
                    statusLabel.toUpperCase(),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          _buildSection(
            title: 'ASSET INFORMATION',
            rows: [
              ('Brand', asset.brand ?? '—'),
              ('Category', asset.categoryName ?? '—'),
              ('Subcategory', asset.subcategory ?? '—'),
              ('Serial Number', asset.serialNumber ?? '—'),
              ('Supplier', asset.supplierName ?? '—'),
              ('Quantity', '${asset.quantity ?? 1}'),
            ],
          ),
          pw.SizedBox(height: 12),

          _buildSection(
            title: 'LOCATION',
            rows: [
              ('Building', asset.buildingName ?? '—'),
              ('Floor', asset.floorName ?? '—'),
              ('Room', asset.roomName ?? '—'),
              ('Full Location', asset.displayLocation),
            ],
          ),
          pw.SizedBox(height: 12),

          _buildSection(
            title: 'PURCHASE & WARRANTY DETAILS',
            rows: [
              ('Unit Price', priceText),
              ('Date Purchased', asset.datePurchased ?? '—'),
              ('Date Delivered', asset.dateDelivered ?? '—'),
              (
                'Warranty',
                warranty.endDateYmd != null
                    ? '${warranty.label} (Ends ${warranty.endDateYmd})'
                    : warranty.label,
              ),
              if (warranty.provider != null)
                ('Warranty Provider', warranty.provider!),
            ],
            description: asset.description,
          ),

          if (asset.specifications.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                border: pw.Border.all(color: _slate200),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'SPECIFICATIONS',
                    style: pw.TextStyle(
                      color: _royalBlue,
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Table(
                    border: pw.TableBorder.all(color: _slate200),
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: _slate50),
                        children: [
                          _tableHeaderCell('Property'),
                          _tableHeaderCell('Value'),
                        ],
                      ),
                      ...asset.specifications.map(
                        (spec) => pw.TableRow(
                          children: [
                            _tableCell(spec.name),
                            _tableCell(spec.value),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          pw.SizedBox(height: 18),
          pw.Center(
            child: pw.Text(
              'Generated on $generatedStamp   |   PPGS Asset Management Mobile',
              style: const pw.TextStyle(color: _slate600, fontSize: 10),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<void> shareOrPrintAssetPdf(Asset asset) async {
    final bytes = await buildAssetPdfBytes(asset);
    final filename =
        'asset-report-${(asset.assetCode ?? asset.id.toString()).replaceAll(RegExp(r"[^A-Za-z0-9_-]"), "_")}.pdf';
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  pw.Widget _buildSection({
    required String title,
    required List<(String, String)> rows,
    String? description,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _slate200),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              color: _royalBlue,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          pw.SizedBox(height: 8),
          ...rows.map(
            (row) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: _slate200)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    row.$1,
                    style: const pw.TextStyle(color: _slate600, fontSize: 11),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Text(
                      row.$2,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        color: _slate900,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (description != null && description.trim().isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              'Description',
              style: pw.TextStyle(
                color: _slate600,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              description.trim(),
              style: const pw.TextStyle(color: _slate900, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _tableHeaderCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            color: _slate600,
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );

  pw.Widget _tableCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(
          text,
          style: const pw.TextStyle(color: _slate900, fontSize: 10),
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
