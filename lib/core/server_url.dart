/// Merapikan alamat server yang diketik pengguna menjadi alamat dasar API.
///
///   "192.168.1.5:8000"        -> "http://192.168.1.5:8000/api"
///   "https://terop.id/"       -> "https://terop.id/api"
///   "https://terop.id/api/"   -> "https://terop.id/api"
///
/// Mengembalikan null bila kosong atau jelas bukan alamat.
String? normalizeServerUrl(String input) {
  var s = input.trim();
  if (s.isEmpty || s.contains(' ')) return null;

  if (!s.startsWith('http://') && !s.startsWith('https://')) {
    s = 'http://$s';
  }
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  if (!s.endsWith('/api')) s = '$s/api';

  final uri = Uri.tryParse(s);
  if (uri == null || uri.host.isEmpty) return null;
  return s;
}
