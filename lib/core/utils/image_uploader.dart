import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Görsel seçme, istemci tarafında sıkıştırma (max 1080px, ~%75 kalite, hedef <200KB)
/// ve Supabase Storage'a `{uid}/{uuid}.jpg` yoluna yükleme yardımcısı.
class ImageUploader {
  ImageUploader(this._client);

  final SupabaseClient _client;
  final ImagePicker _picker = ImagePicker();
  final Uuid _uuid = const Uuid();

  static const int maxWidth = 1080;
  static const int targetMaxBytes = 200 * 1024; // 200 KB hedefi
  static const int hardMaxBytes = 1024 * 1024; // 1 MB bucket sınırı

  /// Galeriden görsel seçer ve sıkıştırılmış JPEG baytlarını döndürür.
  Future<Uint8List?> pickAndCompressImage({
    ImageSource source = ImageSource.gallery,
    int maxDimension = maxWidth,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: maxDimension.toDouble(),
      maxHeight: maxDimension.toDouble(),
    );
    if (picked == null) return null;

    return compressFile(File(picked.path), maxDimension: maxDimension);
  }

  /// Verilen dosyayı 1080px sınırına ve hedef 200 KB altına sıkıştırır.
  Future<Uint8List> compressFile(
    File file, {
    int maxDimension = maxWidth,
  }) async {
    Uint8List? result = await FlutterImageCompress.compressWithFile(
      file.absolute.path,
      minWidth: maxDimension,
      minHeight: maxDimension,
      quality: 75,
      format: CompressFormat.jpeg,
    );

    if (result != null && result.lengthInBytes > targetMaxBytes) {
      final secondPass = await FlutterImageCompress.compressWithList(
        result,
        minWidth: 900,
        minHeight: 900,
        quality: 60,
        format: CompressFormat.jpeg,
      );
      if (secondPass.isNotEmpty) {
        result = secondPass;
      }
    }

    final bytes = result ?? await file.readAsBytes();
    if (bytes.lengthInBytes > hardMaxBytes) {
      throw Exception('Görsel boyutu 1 MB sınırını aşıyor. Lütfen başka bir görsel seçin.');
    }
    return bytes;
  }

  /// Sıkıştırılmış görseli Supabase Storage'a yükler ve herkese açık URL'sini döndürür.
  Future<String> uploadBytes({
    required Uint8List bytes,
    required String bucket,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('Görsel yüklemek için giriş yapmanız gerekiyor.');
    }

    final objectPath = '$userId/${_uuid.v4()}.jpg';
    await _client.storage.from(bucket).uploadBinary(
          objectPath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            cacheControl: '31536000',
            upsert: false,
          ),
        );

    return _client.storage.from(bucket).getPublicUrl(objectPath);
  }
}
