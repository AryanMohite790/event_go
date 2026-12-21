import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../models/certificate_model.dart';
import '../services/certificate_pdf_service.dart';

class CertificatePreviewScreen extends StatefulWidget {
  final CertificateModel certificate;

  const CertificatePreviewScreen({super.key, required this.certificate});

  @override
  State<CertificatePreviewScreen> createState() =>
      _CertificatePreviewScreenState();
}

class _CertificatePreviewScreenState extends State<CertificatePreviewScreen> {
  bool _saving = false;
  bool _sharing = false;

  bool get _isRevoked => widget.certificate.isRevoked;

  Future<void> _downloadCertificate() async {
    if (_isRevoked || _saving) return;

    setState(() => _saving = true);

    try {
      final file = await CertificatePdfService.instance.saveCertificate(
        widget.certificate,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Certificate saved: ${file.path}'),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save certificate: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _shareCertificate() async {
    if (_isRevoked || _sharing) return;

    setState(() => _sharing = true);

    try {
      await CertificatePdfService.instance.shareCertificate(widget.certificate);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share certificate: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final certificate = widget.certificate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Certificate Preview'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Share certificate',
            onPressed: _isRevoked || _sharing ? null : _shareCertificate,
            icon: _sharing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isRevoked
                  ? _buildRevokedMessage()
                  : PdfPreview(
                      build: (format) => CertificatePdfService.instance
                          .generateCertificate(certificate),
                      canChangePageFormat: false,
                      canChangeOrientation: false,
                      allowPrinting: true,
                      allowSharing: true,
                      pdfFileName:
                          'EventGo_${certificate.certificateNumber}.pdf',
                      maxPageWidth: 900,
                    ),
            ),

            if (!_isRevoked) ...[
              _buildVerificationQr(certificate),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _downloadCertificate,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download),
                    label: Text(_saving ? 'Saving...' : 'Save Certificate PDF'),
                  ),
                ),
              ),
            ],

            if (_isRevoked)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'This certificate has been revoked and is no longer valid.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationQr(CertificateModel certificate) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          QrImageView(
            data: certificate.certificateNumber,
            version: QrVersions.auto,
            size: 95,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Certificate QR Code',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Unique identification code for this certificate.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 7),
                SelectableText(
                  certificate.certificateNumber,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevokedMessage() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block, size: 65, color: Colors.red),
          SizedBox(height: 15),
          Text(
            'Certificate Revoked',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'This certificate is no longer valid.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
