import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:image_picker/image_picker.dart';

class EventImageService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<String> uploadEventImage({
    required XFile image,
    required String eventId,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final file = File(image.path);

    if (!await file.exists()) {
      throw Exception('Selected image could not be found.');
    }

    final size = await file.length();

    if (size > 5 * 1024 * 1024) {
      throw Exception('Image must be smaller than 5 MB.');
    }

    final extension = image.path.split('.').last.toLowerCase();

    const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

    if (!allowedExtensions.contains(extension)) {
      throw Exception('Please select a JPG, PNG or WebP image.');
    }

    final evgId = 'EVG-${user.id.toUpperCase()}';
    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$extension';

    final filePath = '$evgId/$eventId/$fileName';

    final contentType = extension == 'png'
        ? 'image/png'
        : extension == 'webp'
        ? 'image/webp'
        : 'image/jpeg';

    await _client.storage
        .from('event-images')
        .upload(
          filePath,
          file,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    return _client.storage.from('event-images').getPublicUrl(filePath);
  }
}
