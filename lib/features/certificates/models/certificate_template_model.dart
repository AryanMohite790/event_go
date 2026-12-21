class CertificateTemplateModel {
  final String templateId;
  final String eventId;
  final String hostUserId;
  final String templateName;
  final String imagePath;
  final Map<String, dynamic> fieldConfig;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CertificateTemplateModel({
    required this.templateId,
    required this.eventId,
    required this.hostUserId,
    required this.templateName,
    required this.imagePath,
    required this.fieldConfig,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CertificateTemplateModel.fromMap(Map<String, dynamic> map) {
    return CertificateTemplateModel(
      templateId: map['template_id'].toString(),
      eventId: map['event_id'].toString(),
      hostUserId: map['host_user_id'].toString(),
      templateName: map['template_name']?.toString() ?? 'My Certificate',
      imagePath: map['image_path']?.toString() ?? '',
      fieldConfig: map['field_config'] is Map
          ? Map<String, dynamic>.from(map['field_config'] as Map)
          : {},
      isActive: map['is_active'] == true,
      createdAt: DateTime.parse(map['created_at'].toString()),
      updatedAt: DateTime.parse(map['updated_at'].toString()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'template_id': templateId,
      'event_id': eventId,
      'host_user_id': hostUserId,
      'template_name': templateName,
      'image_path': imagePath,
      'field_config': fieldConfig,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  CertificateTemplateModel copyWith({
    String? templateName,
    String? imagePath,
    Map<String, dynamic>? fieldConfig,
    bool? isActive,
  }) {
    return CertificateTemplateModel(
      templateId: templateId,
      eventId: eventId,
      hostUserId: hostUserId,
      templateName: templateName ?? this.templateName,
      imagePath: imagePath ?? this.imagePath,
      fieldConfig: fieldConfig ?? this.fieldConfig,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}
