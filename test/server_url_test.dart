import 'package:flutter_test/flutter_test.dart';
import 'package:terop_app/core/server_url.dart';

void main() {
  test('menambah skema http dan /api', () {
    expect(
      normalizeServerUrl('192.168.1.5:8000'),
      equals('http://192.168.1.5:8000/api'),
    );
    expect(
      normalizeServerUrl('localhost:8000'),
      equals('http://localhost:8000/api'),
    );
  });

  test('menghormati https dan merapikan garis miring', () {
    expect(
      normalizeServerUrl('https://terop.contoh.com/'),
      equals('https://terop.contoh.com/api'),
    );
    expect(
      normalizeServerUrl('https://terop.contoh.com/api/'),
      equals('https://terop.contoh.com/api'),
    );
    expect(
      normalizeServerUrl('  https://terop.contoh.com/api  '),
      equals('https://terop.contoh.com/api'),
    );
  });

  test('menolak masukan kosong atau salah', () {
    expect(normalizeServerUrl(''), isNull);
    expect(normalizeServerUrl('   '), isNull);
    expect(normalizeServerUrl('alamat salah'), isNull);
  });
}
