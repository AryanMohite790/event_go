import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/certificate_model.dart';

class CertificatePdfService {
  CertificatePdfService._();

  static final CertificatePdfService instance = CertificatePdfService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Uint8List> generateCertificate(CertificateModel certificate) async {
    if (certificate.isRevoked) {
      throw Exception('This certificate has been revoked.');
    }

    final pdf = pw.Document();
    final pageFormat = PdfPageFormat.a4.landscape;
    final template = certificate.templateKey.toLowerCase();

    if (template == 'custom') {
      final customData = await _getCustomTemplateData(
        certificate.certificateId,
      );

      final imageBytes = await _supabase.storage
          .from('certificate-templates')
          .download(customData.imagePath);

      final backgroundImage = pw.MemoryImage(imageBytes);

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (context) => _buildCustom(
            certificate,
            backgroundImage,
            customData.fieldConfig,
            pageFormat,
          ),
        ),
      );

      return pdf.save();
    }

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.zero,
        build: (context) {
          switch (template) {
            case 'modern':
              return _buildModern(certificate);
            case 'elegant':
              return _buildElegant(certificate);
            case 'classic':
            default:
              return _buildClassic(certificate);
          }
        },
      ),
    );

    return pdf.save();
  }

  // ------------------------------------------------------------
  // QR CODE
  // ------------------------------------------------------------

  pw.Widget _buildQrCode(CertificateModel certificate, {double size = 48}) {
    return pw.Container(
      color: PdfColors.white,
      padding: const pw.EdgeInsets.all(4),
      child: pw.BarcodeWidget(
        barcode: pw.Barcode.qrCode(),
        data: certificate.certificateNumber,
        width: size,
        height: size,
      ),
    );
  }

  // ------------------------------------------------------------
  // CUSTOM TEMPLATE DATA
  // ------------------------------------------------------------

  Future<_CustomTemplateData> _getCustomTemplateData(
    String certificateId,
  ) async {
    final result = await _supabase
        .from('issued_certificates')
        .select('custom_template_image_path, custom_template_field_config')
        .eq('certificate_id', certificateId)
        .maybeSingle();

    if (result == null) {
      throw Exception('Certificate template information was not found.');
    }

    final imagePath = result['custom_template_image_path']?.toString() ?? '';

    if (imagePath.isEmpty) {
      throw Exception('Custom certificate background image is missing.');
    }

    final rawConfig = result['custom_template_field_config'];

    final Map<String, dynamic> fieldConfig = rawConfig is Map
        ? Map<String, dynamic>.from(rawConfig)
        : <String, dynamic>{};

    return _CustomTemplateData(imagePath: imagePath, fieldConfig: fieldConfig);
  }

  pw.Widget _buildCustom(
    CertificateModel certificate,
    pw.MemoryImage backgroundImage,
    Map<String, dynamic> fieldConfig,
    PdfPageFormat pageFormat,
  ) {
    final rawFields = fieldConfig['fields'];

    final Map<String, dynamic> fields = rawFields is Map
        ? Map<String, dynamic>.from(rawFields)
        : <String, dynamic>{};

    final values = <String, String>{
      'participant_name': certificate.attendeeName,
      'event_name': certificate.eventTitle,
      'event_date': _formatDate(certificate.eventStartDate),
      'certificate_number': certificate.certificateNumber,
    };

    final children = <pw.Widget>[
      pw.Positioned.fill(child: pw.Image(backgroundImage, fit: pw.BoxFit.fill)),

      // QR code on custom certificate.
      pw.Positioned(right: 20, bottom: 20, child: _buildQrCode(certificate)),
    ];

    for (final entry in values.entries) {
      final config = fields[entry.key];

      if (config is! Map) {
        continue;
      }

      final x = _numberValue(config['x'], 0.5).clamp(0.0, 1.0);
      final y = _numberValue(config['y'], 0.5).clamp(0.0, 1.0);

      final fontSize = _numberValue(config['fontSize'], 24).clamp(6.0, 100.0);

      final color = _parsePdfColor(config['color']?.toString() ?? '#172554');

      final alignment = _parseAlignment(
        config['alignment']?.toString() ?? 'center',
      );

      const fieldWidthRatio = 0.8;
      final fieldWidth = pageFormat.width * fieldWidthRatio;

      children.add(
        pw.Positioned(
          left: (x * pageFormat.width) - (fieldWidth / 2),
          top: (y * pageFormat.height) - (fontSize / 2),
          child: pw.Container(
            width: fieldWidth,
            alignment: alignment,
            child: pw.Text(
              entry.value,
              textAlign: _parseTextAlignment(
                config['alignment']?.toString() ?? 'center',
              ),
              style: pw.TextStyle(
                fontSize: fontSize,
                color: color,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    return pw.ClipRect(child: pw.Stack(children: children));
  }

  double _numberValue(dynamic value, double fallback) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  PdfColor _parsePdfColor(String value) {
    try {
      var hex = value.replaceAll('#', '').trim();

      if (hex.length == 8) {
        hex = hex.substring(2);
      }

      if (hex.length != 6) {
        return const PdfColor.fromInt(0xFF172554);
      }

      return PdfColor.fromInt(0xFF000000 | int.parse(hex, radix: 16));
    } catch (_) {
      return const PdfColor.fromInt(0xFF172554);
    }
  }

  pw.Alignment _parseAlignment(String value) {
    switch (value.toLowerCase()) {
      case 'left':
        return pw.Alignment.centerLeft;
      case 'right':
        return pw.Alignment.centerRight;
      default:
        return pw.Alignment.center;
    }
  }

  pw.TextAlign _parseTextAlignment(String value) {
    switch (value.toLowerCase()) {
      case 'left':
        return pw.TextAlign.left;
      case 'right':
        return pw.TextAlign.right;
      default:
        return pw.TextAlign.center;
    }
  }

  // ------------------------------------------------------------
  // CLASSIC TEMPLATE
  // ------------------------------------------------------------

  pw.Widget _buildClassic(CertificateModel certificate) {
    const navy = PdfColor.fromInt(0xFF172554);
    const gold = PdfColor.fromInt(0xFFD4A64A);
    const grey = PdfColor.fromInt(0xFF64748B);

    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: gold, width: 5),
      ),
      child: pw.Container(
        margin: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: navy, width: 1.5),
        ),
        child: pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 45, vertical: 25),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'EVENT.GO',
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                  letterSpacing: 3,
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'CERTIFICATE',
                style: pw.TextStyle(
                  fontSize: 34,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'OF PARTICIPATION',
                style: pw.TextStyle(
                  fontSize: 15,
                  color: gold,
                  letterSpacing: 3,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 24),
              pw.Text(
                'This certificate is proudly presented to',
                style: const pw.TextStyle(fontSize: 13, color: grey),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                certificate.attendeeName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 29,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Container(width: 280, height: 1.5, color: gold),
              pw.SizedBox(height: 15),
              pw.Text(
                'For participating in',
                style: const pw.TextStyle(fontSize: 13, color: grey),
              ),
              pw.SizedBox(height: 7),
              pw.Text(
                certificate.eventTitle,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 21,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                'Held on ${_formatDate(certificate.eventStartDate)}',
                style: const pw.TextStyle(fontSize: 12, color: grey),
              ),
              pw.Spacer(),
              _buildFooter(certificate, navy, gold),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // MODERN TEMPLATE
  // ------------------------------------------------------------

  pw.Widget _buildModern(CertificateModel certificate) {
    const coral = PdfColor.fromInt(0xFFF04465);
    const dark = PdfColor.fromInt(0xFF172033);
    const grey = PdfColor.fromInt(0xFF64748B);

    return pw.Container(
      color: PdfColors.white,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: pw.Container(width: 18, color: coral),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(55, 35, 45, 30),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'EVENT.GO',
                  style: pw.TextStyle(
                    fontSize: 17,
                    fontWeight: pw.FontWeight.bold,
                    color: coral,
                    letterSpacing: 2,
                  ),
                ),
                pw.SizedBox(height: 24),
                pw.Text(
                  'CERTIFICATE',
                  style: pw.TextStyle(
                    fontSize: 37,
                    fontWeight: pw.FontWeight.bold,
                    color: dark,
                  ),
                ),
                pw.Text(
                  'OF PARTICIPATION',
                  style: pw.TextStyle(
                    fontSize: 16,
                    color: coral,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                pw.SizedBox(height: 25),
                pw.Text(
                  'AWARDED TO',
                  style: pw.TextStyle(
                    fontSize: 11,
                    color: grey,
                    letterSpacing: 2,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 7),
                pw.Text(
                  certificate.attendeeName,
                  style: pw.TextStyle(
                    fontSize: 30,
                    fontWeight: pw.FontWeight.bold,
                    color: dark,
                  ),
                ),
                pw.SizedBox(height: 14),
                pw.Text(
                  'For successfully participating in',
                  style: const pw.TextStyle(fontSize: 13, color: grey),
                ),
                pw.SizedBox(height: 7),
                pw.Text(
                  certificate.eventTitle,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: coral,
                  ),
                ),
                pw.SizedBox(height: 9),
                pw.Text(
                  'Date: ${_formatDate(certificate.eventStartDate)}',
                  style: const pw.TextStyle(fontSize: 12, color: grey),
                ),
                pw.Spacer(),
                _buildFooter(certificate, dark, coral),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // ELEGANT TEMPLATE
  // ------------------------------------------------------------

  pw.Widget _buildElegant(CertificateModel certificate) {
    const purple = PdfColor.fromInt(0xFF5B3A78);
    const gold = PdfColor.fromInt(0xFFB99A5B);
    const grey = PdfColor.fromInt(0xFF64748B);

    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: purple, width: 2),
      ),
      child: pw.Padding(
        padding: const pw.EdgeInsets.all(22),
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: gold, width: 1.2),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 45, vertical: 25),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'E V E N T . G O',
                style: pw.TextStyle(
                  fontSize: 14,
                  color: purple,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Certificate of Achievement',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 30,
                  fontWeight: pw.FontWeight.bold,
                  color: purple,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'This certificate is presented to',
                style: const pw.TextStyle(fontSize: 13, color: grey),
              ),
              pw.SizedBox(height: 13),
              pw.Text(
                certificate.attendeeName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 29,
                  fontWeight: pw.FontWeight.bold,
                  color: purple,
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Text(
                'In recognition of participation in',
                style: const pw.TextStyle(fontSize: 13, color: grey),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                certificate.eventTitle,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: purple,
                ),
              ),
              pw.SizedBox(height: 9),
              pw.Text(
                _formatDate(certificate.eventStartDate),
                style: const pw.TextStyle(fontSize: 12, color: grey),
              ),
              pw.Spacer(),
              _buildFooter(certificate, purple, gold),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // FOOTER WITH QR CODE
  // ------------------------------------------------------------

  pw.Widget _buildFooter(
    CertificateModel certificate,
    PdfColor textColor,
    PdfColor accentColor,
  ) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: double.infinity,
                height: 1,
                color: accentColor,
              ),
              pw.SizedBox(height: 9),
              pw.Text(
                'EVENT DATE',
                style: pw.TextStyle(
                  fontSize: 8,
                  color: textColor,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                _formatDate(certificate.eventStartDate),
                style: pw.TextStyle(fontSize: 10, color: textColor),
              ),
            ],
          ),
        ),
        pw.SizedBox(width: 15),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'CERTIFICATE NUMBER',
              style: pw.TextStyle(
                fontSize: 8,
                color: textColor,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              certificate.certificateNumber,
              style: pw.TextStyle(fontSize: 9, color: textColor),
            ),
          ],
        ),
        pw.SizedBox(width: 12),
        _buildQrCode(certificate),
      ],
    );
  }

  // ------------------------------------------------------------
  // DATE
  // ------------------------------------------------------------

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    return '${localDate.day.toString().padLeft(2, '0')}/'
        '${localDate.month.toString().padLeft(2, '0')}/'
        '${localDate.year}';
  }

  // ------------------------------------------------------------
  // SAVE PDF
  // ------------------------------------------------------------

  Future<File> saveCertificate(CertificateModel certificate) async {
    final bytes = await generateCertificate(certificate);

    final directory = await getApplicationDocumentsDirectory();

    final safeNumber = certificate.certificateNumber.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    final file = File('${directory.path}/EventGo_Certificate_$safeNumber.pdf');

    await file.writeAsBytes(bytes, flush: true);

    return file;
  }

  // ------------------------------------------------------------
  // SHARE PDF
  // ------------------------------------------------------------

  Future<void> shareCertificate(CertificateModel certificate) async {
    final file = await saveCertificate(certificate);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Event.Go Certificate - ${certificate.eventTitle}',
        text: 'My Event.Go participation certificate.',
      ),
    );
  }

  Future<Uint8List> getCertificateBytes(CertificateModel certificate) {
    return generateCertificate(certificate);
  }
}

class _CustomTemplateData {
  final String imagePath;
  final Map<String, dynamic> fieldConfig;

  const _CustomTemplateData({
    required this.imagePath,
    required this.fieldConfig,
  });
}
