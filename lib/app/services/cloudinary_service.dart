import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Service upload gambar gratis menggunakan Cloudinary (Unsigned Upload Preset).
/// Pastikan `CLOUDINARY_CLOUD_NAME` dan `CLOUDINARY_UPLOAD_PRESET` sudah diisi di `.env`.
class CloudinaryService {
  static String get _cloudName =>
      (dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '').trim();

  static String get _uploadPreset =>
      (dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '').trim();

  /// Upload file gambar ke Cloudinary dan mengembalikan `secure_url`.
  static Future<String> uploadImage(
    File file, {
    required String folder,
    String? publicId,
  }) async {
    if (_cloudName.isEmpty || _uploadPreset.isEmpty) {
      throw Exception(
        'Konfigurasi Cloudinary belum diisi di file .env '
        '(CLOUDINARY_CLOUD_NAME & CLOUDINARY_UPLOAD_PRESET).',
      );
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = 'hikepass/$folder';

    if (publicId != null && publicId.isNotEmpty) {
      request.fields['public_id'] = publicId;
    }

    request.files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gagal upload gambar ke Cloudinary (${response.statusCode}): ${response.body}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final secureUrl = data['secure_url'] as String?;
    if (secureUrl == null || secureUrl.isEmpty) {
      throw Exception('Cloudinary tidak mengembalikan URL gambar.');
    }

    return secureUrl;
  }
}
