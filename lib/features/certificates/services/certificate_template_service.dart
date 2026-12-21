import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../models/certificate_template_model.dart';

class CertificateTemplateService {
  CertificateTemplateService._();

  static final CertificateTemplateService instance =
      CertificateTemplateService._();

  static const String _table = 'certificate_templates';
  static const String _bucket = 'certificate-templates';

  SupabaseClient get _db => SupabaseService.client;

  String _currentEvgId() {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    return 'EVG-${user.id.toUpperCase()}';
  }

  Future<String> uploadTemplateImage({
    required String eventId,
    required File imageFile,
  }) async {
    if (eventId.trim().isEmpty) {
      throw ArgumentError('Event ID is required.');
    }

    if (!await imageFile.exists()) {
      throw Exception('Selected image file does not exist.');
    }

    final extension = imageFile.path.split('.').last.toLowerCase();

    if (!['jpg', 'jpeg', 'png'].contains(extension)) {
      throw Exception('Only JPG and PNG images are supported.');
    }

    final fileSize = await imageFile.length();

    if (fileSize > 5 * 1024 * 1024) {
      throw Exception('Certificate image must be smaller than 5 MB.');
    }

    final evgId = _currentEvgId();

    final fileName =
        'template_${DateTime.now().microsecondsSinceEpoch}.$extension';

    final storagePath = '$evgId/$eventId/$fileName';

    await SupabaseService.guard(
      () => _db.storage
          .from(_bucket)
          .upload(
            storagePath,
            imageFile,
            fileOptions: FileOptions(
              contentType: extension == 'png' ? 'image/png' : 'image/jpeg',
              upsert: false,
            ),
          ),
    );

    return storagePath;
  }

  Future<CertificateTemplateModel> saveTemplate({
    String? templateId,
    required String eventId,
    required String templateName,
    required String imagePath,
    required Map<String, dynamic> fieldConfig,
  }) async {
    final evgId = _currentEvgId();

    if (eventId.trim().isEmpty ||
        templateName.trim().isEmpty ||
        imagePath.trim().isEmpty) {
      throw ArgumentError('Template information is incomplete.');
    }

    final data = {
      'event_id': eventId,
      'host_user_id': evgId,
      'template_name': templateName.trim(),
      'image_path': imagePath,
      'field_config': fieldConfig,
      'is_active': true,
      'updated_at': DateTime.now().toIso8601String(),
    };

    final result = await SupabaseService.guard(() async {
      if (templateId == null) {
        return await _db.from(_table).insert(data).select().single();
      }

      return await _db
          .from(_table)
          .update(data)
          .eq('template_id', templateId)
          .select()
          .single();
    });

    return CertificateTemplateModel.fromMap(Map<String, dynamic>.from(result));
  }

  Future<List<CertificateTemplateModel>> getTemplatesByEvent(
    String eventId,
  ) async {
    if (eventId.trim().isEmpty) return [];

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('event_id', eventId)
          .order('created_at', ascending: false),
    );

    return rows
        .map(
          (row) =>
              CertificateTemplateModel.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  Future<String> getTemplateImageUrl(String imagePath) async {
    if (imagePath.trim().isEmpty) {
      throw ArgumentError('Image path is required.');
    }

    return await SupabaseService.guard(
      () => _db.storage.from(_bucket).createSignedUrl(imagePath, 3600),
    );
  }

  Future<void> deleteTemplate(String templateId) async {
    if (templateId.trim().isEmpty) return;

    final template = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select('image_path')
          .eq('template_id', templateId)
          .single(),
    );

    final imagePath = template['image_path']?.toString();

    await SupabaseService.guard(
      () => _db.from(_table).delete().eq('template_id', templateId),
    );

    if (imagePath != null && imagePath.isNotEmpty) {
      await SupabaseService.guard(
        () => _db.storage.from(_bucket).remove([imagePath]),
      );
    }
  }
}
