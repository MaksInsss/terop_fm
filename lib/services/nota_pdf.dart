import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/format.dart';
import '../models/order.dart';

/// Nama file yang aman, mis. "nota-INV-001.pdf".
String _namaFile(Order o) =>
    'nota-${o.nomorNota.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-')}.pdf';

/// Noto Sans mendukung Unicode. Diunduh sekali lalu disimpan oleh paket
/// printing; bila gagal (mis. offline) dipakai font bawaan PDF.
Future<pw.ThemeData?> _tema() async {
  try {
    return pw.ThemeData.withFont(
      base: await PdfGoogleFonts.notoSansRegular(),
      bold: await PdfGoogleFonts.notoSansBold(),
    );
  } catch (_) {
    return null;
  }
}

/// Susun nota pesanan untuk pelanggan (tanpa data upah pekerja).
Future<List<int>> _susunNota(Order order, PdfPageFormat format) async {
  final tema = await _tema();
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/images/logo_fajar_mas.png')).buffer
        .asUint8List(),
  );
  final doc = pw.Document(theme: tema);

  // Font bawaan hanya mengenal huruf Latin; karakter lain (mis. emoji) diganti.
  String teks(String s) => tema != null
      ? s
      : String.fromCharCodes(
          s.runes.map((r) => r == 10 || (r >= 32 && r <= 255) ? r : 63),
        );
  final tebal = pw.TextStyle(fontWeight: pw.FontWeight.bold);

  pw.Widget info(String label, String nilai) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 3),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(width: 110, child: pw.Text(label)),
        pw.Expanded(child: pw.Text(': ${teks(nilai)}')),
      ],
    ),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: format,
      build: (_) => [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Image(logo, width: 220),
            pw.Text(
              'NOTA SEWA TEROP',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(),
        info('Nomor nota', order.nomorNota),
        info('Kasir', order.namaKasir),
        info('Pemesan', order.namaPemesan),
        info('Dibutuhkan', formatTanggal(order.tanggalDibutuhkan)),
        info('Alamat', order.alamat),
        info('Pembayaran', order.statusPembayaran),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: ['Barang', 'Jumlah', 'Harga', 'Subtotal'],
          data: [
            for (final i in order.items)
              [
                teks(i.namaProduk),
                '${i.jumlah}',
                formatRupiah(i.hargaSatuan),
                formatRupiah(i.subtotal),
              ],
          ],
          headerStyle: tebal,
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          columnWidths: {
            0: const pw.FlexColumnWidth(4),
            1: const pw.FlexColumnWidth(1.4),
            2: const pw.FlexColumnWidth(2.3),
            3: const pw.FlexColumnWidth(2.3),
          },
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.center,
            2: pw.Alignment.centerRight,
            3: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 10),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              if (order.diskon > 0) ...[
                pw.Text(
                  'Subtotal: ${formatRupiah(order.totalBayar + order.diskon)}',
                ),
                pw.Text('Diskon: - ${formatRupiah(order.diskon)}'),
                pw.SizedBox(height: 4),
              ],
              pw.Text(
                'Total: ${formatRupiah(order.totalBayar)}',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        if ((order.catatan ?? '').trim().isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text('Catatan:', style: tebal),
          pw.Text(teks(order.catatan!)),
        ],
      ],
    ),
  );

  return doc.save();
}

/// Buka dialog cetak bawaan perangkat.
Future<void> cetakNota(Order order) => Printing.layoutPdf(
  name: _namaFile(order),
  onLayout: (format) async =>
      Uint8List.fromList(await _susunNota(order, format)),
);

/// Simpan (web: unduh) atau bagikan nota sebagai file PDF.
Future<void> bagikanNotaPdf(Order order) async {
  final bytes = await _susunNota(order, PdfPageFormat.a4);
  await Printing.sharePdf(
    bytes: Uint8List.fromList(bytes),
    filename: _namaFile(order),
  );
}