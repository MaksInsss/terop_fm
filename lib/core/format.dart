// Format angka dan tanggal gaya Indonesia. Dart murni agar mudah diuji.

const _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// 1500000 -> "Rp 1.500.000"
String formatRupiah(int n) {
  final s = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}Rp $buf';
}

/// DateTime(2026, 2, 12) -> "12 Feb 2026"
String formatTanggal(DateTime? d) =>
    d == null ? '-' : '${d.day} ${_bulan[d.month - 1]} ${d.year}';

/// Bentuk yang dipakai API: "2026-02-12".
String formatTanggalApi(DateTime d) {
  String dua(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${dua(d.month)}-${dua(d.day)}';
}

/// Membaca "2026-02-12" (atau ISO dengan jam; jamnya diabaikan) menjadi tanggal
/// lokal tanpa jam, sehingga tidak bergeser sehari karena zona waktu.
DateTime? parseTanggal(String? s) {
  if (s == null || s.length < 10) return null;
  final p = s.substring(0, 10).split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  final d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  return DateTime(y, m, d);
}
