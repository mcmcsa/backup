import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../shared/models/qr_code_history_model.dart';
import '../../../shared/services/qr_code_history_service.dart';
import '../../../shared/providers/theme_provider.dart';

class QRCodeHistoryPage extends StatefulWidget {
  const QRCodeHistoryPage({super.key});

  @override
  State<QRCodeHistoryPage> createState() => _QRCodeHistoryPageState();
}

class _QRCodeHistoryPageState extends State<QRCodeHistoryPage> {
  List<QRCodeHistory> _history = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final data = await QRCodeHistoryService.getHistory();
      if (mounted) setState(() { _history = data; _isLoading = false; });
    } catch (e) {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  pw.Widget _buildPrintableQrCard(QRCodeHistory qr) {
    final roomLabel = (qr.roomName != null && qr.roomName!.trim().isNotEmpty)
        ? qr.roomName!
        : (qr.roomId != null && qr.roomId!.trim().isNotEmpty)
            ? qr.roomId!
            : 'Room QR';

    return pw.Container(
      height: 200,
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: PdfColors.grey400, width: 1.2),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            roomLabel,
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.black,
            ),
            textAlign: pw.TextAlign.center,
            maxLines: 1,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            [
              if ((qr.building ?? '').isNotEmpty) qr.building!,
              if ((qr.department ?? '').isNotEmpty) qr.department!,
            ].join(' - ').isEmpty
                ? ((qr.roomId ?? '').isNotEmpty ? 'ID: ${qr.roomId}' : 'Campus Facility')
                : [
                    if ((qr.building ?? '').isNotEmpty) qr.building!,
                    if ((qr.department ?? '').isNotEmpty) qr.department!,
                  ].join(' - '),
            style: const pw.TextStyle(
              fontSize: 10,
              color: PdfColors.grey700,
            ),
            textAlign: pw.TextAlign.center,
            maxLines: 1,
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(5),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: PdfColors.grey300, width: 1),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: qr.qrCodeValue,
              width: 112,
              height: 112,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Scan for Maintenance Request',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.teal800,
            ),
            textAlign: pw.TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _printSingleQr(QRCodeHistory qr) async {
    try {
      final doc = pw.Document();
      final roomLabel = (qr.roomName != null && qr.roomName!.trim().isNotEmpty)
          ? qr.roomName!
          : 'Room QR';

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'Room QR Code',
                  style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  roomLabel,
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                ),
                if ((qr.building ?? '').isNotEmpty || (qr.department ?? '').isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    [
                      if ((qr.building ?? '').isNotEmpty) qr.building!,
                      if ((qr.department ?? '').isNotEmpty) qr.department!,
                    ].join(' • '),
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ],
                pw.SizedBox(height: 28),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qr.qrCodeValue,
                  width: 220,
                  height: 220,
                ),
                pw.SizedBox(height: 20),
                pw.Text('Created: ${_formatDate(qr.createdAt)}', style: const pw.TextStyle(fontSize: 11)),
              ],
            );
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (_) async => doc.save(),
        name: '${roomLabel.replaceAll(' ', '_')}_QR.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to print QR code: $e')),
      );
    }
  }

  Future<void> _printAllQr() async {
    final printableHistory = _history
        .where((qr) => qr.qrCodeValue.trim().isNotEmpty)
        .toList();

    if (printableHistory.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No QR codes available to print.')),
      );
      return;
    }

    try {
      final doc = pw.Document();

      // Long Bond Paper size: 8.5 inches x 13.0 inches (Philippine Folio)
      // Content is adjusted towards the top with safe clearance at the bottom
      // so physical desktop printers never clip or cut off the bottom QR codes.
      const longBondFormat = PdfPageFormat(
        8.5 * PdfPageFormat.inch,
        13.0 * PdfPageFormat.inch,
        marginTop: 0.35 * PdfPageFormat.inch,
        marginBottom: 0.65 * PdfPageFormat.inch,
        marginLeft: 0.4 * PdfPageFormat.inch,
        marginRight: 0.4 * PdfPageFormat.inch,
      );

      const qrPerPage = 6;
      final totalPages = (printableHistory.length / qrPerPage).ceil();

      for (var pageIdx = 0; pageIdx < totalPages; pageIdx++) {
        final startIdx = pageIdx * qrPerPage;
        final chunk = printableHistory.sublist(
          startIdx,
          (startIdx + qrPerPage).clamp(0, printableHistory.length),
        );

        doc.addPage(
          pw.Page(
            pageFormat: longBondFormat,
            build: (context) {
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'PSU Maintenance System - Room QR Codes',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal900,
                        ),
                      ),
                      pw.Text(
                        'Page ${pageIdx + 1} of $totalPages (${printableHistory.length} QR codes)',
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Divider(color: PdfColors.grey400, thickness: 0.8),
                  pw.SizedBox(height: 8),
                  for (var r = 0; r < 3; r++) ...[
                    if (r * 2 < chunk.length) ...[
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: _buildPrintableQrCard(chunk[r * 2]),
                          ),
                          pw.SizedBox(width: 14),
                          if (r * 2 + 1 < chunk.length) ...[
                            pw.Expanded(
                              child: _buildPrintableQrCard(chunk[r * 2 + 1]),
                            ),
                          ] else ...[
                            pw.Expanded(child: pw.SizedBox()),
                          ],
                        ],
                      ),
                      if (r < 2 && (r + 1) * 2 < chunk.length)
                        pw.SizedBox(height: 10),
                    ],
                  ],
                ],
              );
            },
          ),
        );
      }

      await Printing.layoutPdf(
        onLayout: (_) async => doc.save(),
        name: 'All_Room_QR_Codes_LongBond.pdf',
        format: longBondFormat,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to print all QR codes: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      backgroundColor: themeProvider.backgroundColor,
      appBar: AppBar(
        backgroundColor: themeProvider.cardColor,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black12,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: themeProvider.textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'QR Code History',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: themeProvider.textColor,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: _history.isEmpty ? null : _printAllQr,
              icon: const Icon(Icons.print_rounded, size: 18, color: Color(0xFF0F766E)),
              label: const Text(
                'Print All',
                style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F766E)),
              ),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                backgroundColor: const Color(0xFF0F766E).withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF4169E1)))
          : _history.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.qr_code_2, size: 64, color: themeProvider.subtitleColor.withValues(alpha: 0.4)),
                      const SizedBox(height: 16),
                      Text(
                        'No QR codes generated yet',
                        style: TextStyle(fontSize: 16, color: themeProvider.subtitleColor),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadHistory,
                  color: const Color(0xFF4169E1),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _history.length,
                    itemBuilder: (context, index) {
                      final qr = _history[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: themeProvider.cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: themeProvider.borderColor),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: themeProvider.isDarkMode ? 0.2 : 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: QrImageView(
                                data: qr.qrCodeValue,
                                version: QrVersions.auto,
                                size: 60,
                                gapless: true,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    qr.roomName ?? qr.qrCodeValue,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: themeProvider.textColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if ((qr.building != null && qr.building!.isNotEmpty) ||
                                      (qr.department != null && qr.department!.isNotEmpty)) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        if (qr.building != null && qr.building!.isNotEmpty) qr.building!,
                                        if (qr.department != null && qr.department!.isNotEmpty) qr.department!,
                                      ].join(' • '),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF4169E1),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 3),
                                  Text(
                                    'Created: ${_formatDate(qr.createdAt)}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: themeProvider.subtitleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 4,
                                    runSpacing: 2,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.qr_code_scanner,
                                            size: 13,
                                            color: themeProvider.subtitleColor,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${qr.scannedCount} scan${qr.scannedCount != 1 ? 's' : ''}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: themeProvider.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (qr.lastScanned != null)
                                        Text(
                                          '• Last: ${_formatDate(qr.lastScanned!)}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: themeProvider.subtitleColor,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: qr.isActive
                                        ? const Color(0xFF059669).withValues(alpha: 0.12)
                                        : Colors.red.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    qr.isActive ? 'Active' : 'Inactive',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: qr.isActive ? const Color(0xFF059669) : Colors.red,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _printSingleQr(qr),
                                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 14),
                                  label: const Text('Print', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                    side: BorderSide(color: const Color(0xFF4169E1).withValues(alpha: 0.4)),
                                    foregroundColor: const Color(0xFF4169E1),
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
