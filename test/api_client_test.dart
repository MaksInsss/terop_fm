// Tes ApiClient (Dio) memakai adapter palsu, tanpa jaringan.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terop_app/core/api_client.dart';
import 'package:terop_app/core/api_exception.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, int status) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

ApiClient _client(_FakeAdapter adapter) {
  final dio = Dio()..httpClientAdapter = adapter;
  return ApiClient(baseUrl: 'http://x/api', dio: dio);
}

void main() {
  test('GET: mengurai JSON, menyambung alamat, dan mengirim Bearer token', () async {
    final adapter = _FakeAdapter((_) => _json({'data': [1, 2]}, 200));
    final client = _client(adapter)..token = 'abc123';

    final res = await client.get('/products');

    expect(res, equals({'data': [1, 2]}));
    expect(adapter.last!.method, equals('GET'));
    expect(adapter.last!.uri.toString(), equals('http://x/api/products'));
    expect(adapter.last!.headers['Authorization'], equals('Bearer abc123'));
    expect(adapter.last!.headers['Accept'], equals('application/json'));
  });

  test('tanpa token: tidak ada header Authorization', () async {
    final adapter = _FakeAdapter((_) => _json({}, 200));
    await _client(adapter).get('/login');
    expect(adapter.last!.headers.containsKey('Authorization'), isFalse);
  });

  test('POST: body dikirim', () async {
    final adapter = _FakeAdapter((_) => _json({'ok': true}, 200));
    await _client(adapter).post('/login', {'email': 'a@b.c'});
    expect(adapter.last!.method, equals('POST'));
    expect(adapter.last!.data, equals({'email': 'a@b.c'}));
  });

  test('baseUrl bisa diganti saat berjalan', () async {
    final adapter = _FakeAdapter((_) => _json({}, 200));
    final client = _client(adapter)..baseUrl = 'http://y:8000/api';
    await client.get('/me');
    expect(adapter.last!.uri.toString(), equals('http://y:8000/api/me'));
    expect(client.baseUrl, equals('http://y:8000/api'));
  });

  test('respons kosong menghasilkan null', () async {
    final adapter = _FakeAdapter((_) => ResponseBody.fromString('', 204));
    expect(await _client(adapter).delete('/products/1'), isNull);
  });

  test('422: memakai pesan kolom pertama', () async {
    final adapter = _FakeAdapter(
      (_) => _json({
        'message': 'The given data was invalid.',
        'errors': {
          'email': ['Email atau kata sandi salah.'],
        },
      }, 422),
    );
    try {
      await _client(adapter).post('/login', {});
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.statusCode, equals(422));
      expect(e.displayMessage, equals('Email atau kata sandi salah.'));
      expect(e.isNetworkError, isFalse);
    }
  });

  test('401: memanggil onUnauthorized sekali dan menandai isUnauthorized', () async {
    final adapter = _FakeAdapter((_) => _json({'message': 'Unauthenticated.'}, 401));
    var calls = 0;
    final client = _client(adapter)..onUnauthorized = () => calls++;
    try {
      await client.get('/me');
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.isUnauthorized, isTrue);
    }
    expect(calls, equals(1));
  });

  test('500 non-JSON: memakai pesan bawaan', () async {
    final adapter = _FakeAdapter(
      (_) => ResponseBody.fromString('<html>boom</html>', 500),
    );
    try {
      await _client(adapter).get('/orders');
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.statusCode, equals(500));
      expect(e.message, contains('server'));
    }
  });

  test('timeout: dianggap kesalahan jaringan', () async {
    final adapter = _FakeAdapter(
      (o) => throw DioException(
        requestOptions: o,
        type: DioExceptionType.connectionTimeout,
      ),
    );
    try {
      await _client(adapter).get('/me');
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.isNetworkError, isTrue);
      expect(e.message, contains('waktu habis'));
    }
  });

  test('200 tetapi bukan JSON: pesan alamat server', () async {
    final adapter = _FakeAdapter(
      (_) => ResponseBody.fromString('<html>Welcome</html>', 200),
    );
    try {
      await _client(adapter).get('/me');
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.message, contains('tidak dikenali'));
      expect(e.statusCode, equals(200));
    }
  });
}
