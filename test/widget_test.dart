// Tes format angka & tanggal gaya Indonesia.
import 'package:flutter_test/flutter_test.dart';
import 'package:terop_app/core/format.dart';

void main() {
  group('formatRupiah', () {
    test('memakai titik sebagai pemisah ribuan', () {
      expect(formatRupiah(0), equals('Rp 0'));
      expect(formatRupiah(999), equals('Rp 999'));
      expect(formatRupiah(1000), equals('Rp 1.000'));
      expect(formatRupiah(300000), equals('Rp 300.000'));
      expect(formatRupiah(1350000), equals('Rp 1.350.000'));
      expect(formatRupiah(1234567890), equals('Rp 1.234.567.890'));
    });

    test('angka negatif', () {
      expect(formatRupiah(-25000), equals('-Rp 25.000'));
    });
  });

  group('tanggal', () {
    test('formatTanggal', () {
      expect(formatTanggal(DateTime(2026, 2, 12)), equals('12 Feb 2026'));
      expect(formatTanggal(DateTime(2027, 5, 1)), equals('1 Mei 2027'));
      expect(formatTanggal(null), equals('-'));
    });

    test('formatTanggalApi memberi nol di depan', () {
      expect(formatTanggalApi(DateTime(2027, 2, 1)), equals('2027-02-01'));
      expect(formatTanggalApi(DateTime(2026, 12, 31)), equals('2026-12-31'));
    });

    test('parseTanggal tidak bergeser zona waktu', () {
      final d = parseTanggal('2026-02-12')!;
      expect(d.year, equals(2026));
      expect(d.month, equals(2));
      expect(d.day, equals(12));
      // ISO lengkap: jamnya diabaikan, tanggalnya tetap
      expect(parseTanggal('2026-02-12T23:59:59.000000Z')!.day, equals(12));
    });

    test('parseTanggal menolak masukan rusak', () {
      expect(parseTanggal(null), isNull);
      expect(parseTanggal(''), isNull);
      expect(parseTanggal('12/02/2026'), isNull);
      expect(parseTanggal('2026-13-45'), isNull);
    });
  });
}
