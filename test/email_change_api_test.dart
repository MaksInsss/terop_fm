// Tes endpoint ganti email di TeropApi, memakai adapter palsu (tanpa jaringan).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terop_app/core/api_client.dart';
import 'package:terop_app/core/api_exception.dart';
import 'package:terop_app/services/terop_api.dart';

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

TeropApi _api(_FakeAdapter adapter) {
  final dio = Dio()..httpClientAdapter = adapter;
  return TeropApi(ApiClient(baseUrl: 'http://x/api', dio: dio));
}

void main() {
  test('requestEmailChange: mengirim email + kata sandi dan membaca jeda kirim ulang', () async {
    final adapter = _FakeAdapter(
      (_) => _json({
        'message': 'Kode verifikasi dikirim ke baru@mail.com.',
        'data': {'email': 'baru@mail.com', 'expires_in': 900, 'resend_in': 60},
      }, 200),
    );

    final res = await _api(adapter).requestEmailChange(
      email: 'Baru@Mail.com',
      currentPassword: 'rahasia',
    );

    expect(adapter.last!.method, equals('POST'));
    expect(adapter.last!.uri.path, equals('/api/me/email/request'));
    expect(
      adapter.last!.data,
      equals({'email': 'Baru@Mail.com', 'current_password': 'rahasia'}),
    );
    expect(res.email, equals('baru@mail.com'));
    expect(res.resendIn, equals(60));
  });

  test('requestEmailChange: 429 (jeda kirim ulang) menjadi ApiException', () async {
    final adapter = _FakeAdapter(
      (_) => _json({'message': 'Tunggu 42 detik sebelum meminta kode lagi.'}, 429),
    );

    try {
      await _api(adapter).requestEmailChange(
        email: 'baru@mail.com',
        currentPassword: 'x',
      );
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.statusCode, equals(429));
      expect(e.displayMessage, contains('42 detik'));
    }
  });

  test('verifyEmailChange: mengirim kode dan mengembalikan user dengan email baru', () async {
    final adapter = _FakeAdapter(
      (_) => _json({
        'data': {
          'id': 1,
          'name': 'Budi',
          'email': 'baru@mail.com',
          'role': 'user',
          'avatar_url': null,
        },
      }, 200),
    );

    final user = await _api(adapter).verifyEmailChange('123456');

    expect(adapter.last!.uri.path, equals('/api/me/email/verify'));
    expect(adapter.last!.data, equals({'code': '123456'}));
    expect(user.email, equals('baru@mail.com'));
  });

  test('verifyEmailChange: kode salah (422) menampilkan pesan dari server', () async {
    final adapter = _FakeAdapter(
      (_) => _json({
        'message': 'The given data was invalid.',
        'errors': {
          'code': ['Kode salah. Sisa percobaan: 4.'],
        },
      }, 422),
    );

    try {
      await _api(adapter).verifyEmailChange('000000');
      fail('seharusnya melempar ApiException');
    } on ApiException catch (e) {
      expect(e.statusCode, equals(422));
      expect(e.displayMessage, equals('Kode salah. Sisa percobaan: 4.'));
    }
  });

  test('updateProfile: hanya mengirim nama', () async {
    final adapter = _FakeAdapter(
      (_) => _json({
        'data': {'id': 1, 'name': 'Baru', 'email': 'a@b.co', 'role': 'user'},
      }, 200),
    );

    await _api(adapter).updateProfile(name: 'Baru');

    expect(adapter.last!.method, equals('PATCH'));
    expect(adapter.last!.data, equals({'name': 'Baru'}));
  });
}
