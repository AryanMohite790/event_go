class CertificateModel {
  final String certificateId;
  final String certificateNumber;
  final String registrationId;
  final String eventId;
  final String userId;
  final String hostUserId;
  final String attendeeName;
  final String eventTitle;
  final DateTime eventStartDate;
  final String eventVenue;
  final String certificateType;
  final String templateKey;
  final String status;
  final DateTime issuedAt;

  // Custom template snapshot fields.
  final String? customTemplateId;
  final String? customTemplateName;
  final String? customTemplateImagePath;
  final Map<String, dynamic>? customTemplateFieldConfig;

  const CertificateModel({
    required this.certificateId,
    required this.certificateNumber,
    required this.registrationId,
    required this.eventId,
    required this.userId,
    required this.hostUserId,
    required this.attendeeName,
    required this.eventTitle,
    required this.eventStartDate,
    required this.eventVenue,
    required this.certificateType,
    required this.templateKey,
    required this.status,
    required this.issuedAt,
    this.customTemplateId,
    this.customTemplateName,
    this.customTemplateImagePath,
    this.customTemplateFieldConfig,
  });

  factory CertificateModel.fromMap(Map<String, dynamic> map) {
    return CertificateModel(
      certificateId: map['certificate_id'].toString(),
      certificateNumber: map['certificate_number'].toString(),
      registrationId: map['registration_id'].toString(),
      eventId: map['event_id'].toString(),
      userId: map['user_id'].toString(),
      hostUserId: map['host_user_id'].toString(),
      attendeeName: map['attendee_name'].toString(),
      eventTitle: map['event_title'].toString(),
      eventStartDate: DateTime.parse(map['event_start_date'].toString()),
      eventVenue: map['event_venue'].toString(),
      certificateType: map['certificate_type'].toString(),
      templateKey: map['template_key'].toString(),
      status: map['status'].toString(),
      issuedAt: DateTime.parse(map['issued_at'].toString()),

      customTemplateId: map['custom_template_id']?.toString(),
      customTemplateName: map['custom_template_name']?.toString(),
      customTemplateImagePath: map['custom_template_image_path']?.toString(),

      customTemplateFieldConfig: map['custom_template_field_config'] is Map
          ? Map<String, dynamic>.from(
              map['custom_template_field_config'] as Map,
            )
          : null,
    );
  }

  bool get isIssued => status == 'issued';

  bool get isRevoked => status == 'revoked';

  bool get isCustomTemplate =>
      templateKey == 'custom' &&
      customTemplateImagePath != null &&
      customTemplateImagePath!.isNotEmpty;
}
