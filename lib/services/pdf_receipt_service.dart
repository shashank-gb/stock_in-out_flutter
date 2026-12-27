import 'dart:io';
import 'dart:ui';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/product.dart';
import '../providers/settings_provider.dart';

class PdfReceiptService {
  static Future<File> generateSaleEstimatePdf(TransactionEvent event, SettingsState settings) async {
    final pdf = pw.Document();
    final currencyFormatter = NumberFormat.currency(symbol: 'Rs. ', locale: 'en_IN', decimalDigits: 0);

    final titleLabel = settings.documentTitle.trim().isNotEmpty ? settings.documentTitle.trim() : 'ESTIMATE';
    final shopName = settings.shopName.trim().isNotEmpty ? settings.shopName.trim() : 'Metal Utensils Store';
    final footerTerms = settings.footerTerms.trim().isNotEmpty
        ? settings.footerTerms.trim()
        : '* This is an estimate/quotation only, not a tax invoice. Prices subject to change.';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Full-Width Dark Slate Header Banner (#1E293B)
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(28),
                color: PdfColor.fromHex('1E293B'),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          shopName,
                          style: pw.TextStyle(
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        if (settings.shopPhone.trim().isNotEmpty)
                          pw.Text(
                            'Phone / WhatsApp: ${settings.shopPhone.trim()}',
                            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey300),
                          ),
                        if (settings.shopAddress.trim().isNotEmpty)
                          pw.Text(
                            settings.shopAddress.trim(),
                            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey300),
                          ),
                      ],
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('059669'),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Text(
                        titleLabel,
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Document Body Container
              pw.Padding(
                padding: const pw.EdgeInsets.all(28),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Metadata Two-Column Card (#F8FAFC)
                    pw.Container(
                      padding: const pw.EdgeInsets.all(14),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('F8FAFC'),
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: PdfColor.fromHex('E2E8F0')),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('PREPARED FOR:', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('64748B'))),
                              pw.SizedBox(height: 2),
                              pw.Text(
                                event.partyName != null && event.partyName!.isNotEmpty ? event.partyName! : 'Walk-in Customer',
                                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('0F172A')),
                              ),
                            ],
                          ),
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Text('ESTIMATE NO: ${event.billNumber}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('0F172A'))),
                              pw.SizedBox(height: 2),
                              pw.Text('DATE: ${DateFormat('dd MMM yyyy hh:mm:ss a').format(event.date)}', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromHex('64748B'))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 20),

                    // Zebra-Striped Itemized Table
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColor.fromHex('E2E8F0'), width: 0.5),
                      columnWidths: {
                        0: const pw.FixedColumnWidth(28),
                        1: const pw.FlexColumnWidth(3),
                        2: const pw.FixedColumnWidth(70),
                        3: const pw.FixedColumnWidth(80),
                        4: const pw.FixedColumnWidth(90),
                      },
                      children: [
                        // Table Header (#334155)
                        pw.TableRow(
                          decoration: pw.BoxDecoration(color: PdfColor.fromHex('334155')),
                          children: [
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(8),
                              child: pw.Text('#', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white)),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(8),
                              child: pw.Text('ITEM DESCRIPTION', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white)),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(8),
                              child: pw.Text('QTY / WT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white), textAlign: pw.TextAlign.center),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(8),
                              child: pw.Text('RATE (Rs.)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white), textAlign: pw.TextAlign.right),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(8),
                              child: pw.Text('AMOUNT (Rs.)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white), textAlign: pw.TextAlign.right),
                            ),
                          ],
                        ),

                        // Zebra Rows
                        ...List.generate(event.items.length, (idx) {
                          final item = event.items[idx];
                          final isEven = idx % 2 == 0;
                          final rowBg = isEven ? PdfColors.white : PdfColor.fromHex('F8FAFC');

                          return pw.TableRow(
                            decoration: pw.BoxDecoration(color: rowBg),
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text('${idx + 1}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(item.productName, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('0F172A'))),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(item.unit.formatQuantity(item.quantity), style: const pw.TextStyle(fontSize: 10), textAlign: pw.TextAlign.center),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(currencyFormatter.format(item.unitPrice), style: const pw.TextStyle(fontSize: 10), textAlign: pw.TextAlign.right),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(currencyFormatter.format(item.lineTotal), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('0F172A')), textAlign: pw.TextAlign.right),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                    pw.SizedBox(height: 16),

                    // Highlighted Summary Card (#EFF6FF with #2563EB border)
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.end,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex('EFF6FF'),
                            borderRadius: pw.BorderRadius.circular(8),
                            border: pw.Border.all(color: PdfColor.fromHex('2563EB'), width: 1),
                          ),
                          child: pw.Row(
                            children: [
                              pw.Text('ESTIMATED TOTAL: ', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('1E293B'))),
                              pw.Text(
                                currencyFormatter.format(event.totalAmount),
                                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('2563EB')),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 20),

                    // Payment / UPI Note
                    if (settings.upiOrPaymentNote.trim().isNotEmpty) ...[
                      pw.Container(
                        width: double.infinity,
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromHex('F8FAFC'),
                          borderRadius: pw.BorderRadius.circular(6),
                          border: pw.Border.all(color: PdfColor.fromHex('E2E8F0'), width: 0.5),
                        ),
                        child: pw.Text(
                          'Payment Details: ${settings.upiOrPaymentNote.trim()}',
                          style: pw.TextStyle(fontSize: 9, color: PdfColor.fromHex('334155')),
                        ),
                      ),
                      pw.SizedBox(height: 16),
                    ],

                    pw.SizedBox(height: 20),

                    // Footer Disclaimer
                    pw.Divider(thickness: 0.5, color: PdfColor.fromHex('CBD5E1')),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      footerTerms,
                      style: pw.TextStyle(fontSize: 8, color: PdfColor.fromHex('64748B')),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    final outputDir = await getTemporaryDirectory();
    final cleanRef = event.billNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${outputDir.path}/Estimate_$cleanRef.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static Future<void> shareSaleEstimate(TransactionEvent event, SettingsState settings) async {
    try {
      final file = await generateSaleEstimatePdf(event, settings);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '${settings.documentTitle} ${event.billNumber} from ${settings.shopName}',
        sharePositionOrigin: const Rect.fromLTWH(0, 0, 100, 100),
      );
    } catch (e) {
      final cleanMsg = e.toString().replaceAll('PlatformException', '');
      throw Exception('PDF share error: $cleanMsg');
    }
  }
}
