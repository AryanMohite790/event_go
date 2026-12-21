import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_colors.dart';
import '../services/certificate_verification_service.dart';

class CertificateVerificationScreen extends StatefulWidget {
  final String? certificateNumber;

  const CertificateVerificationScreen({super.key, this.certificateNumber});

  @override
  State<CertificateVerificationScreen> createState() =>
      _CertificateVerificationScreenState();
}

class _CertificateVerificationScreenState
    extends State<CertificateVerificationScreen> {
  final TextEditingController _controller = TextEditingController();

  bool _loading = false;
  bool _searched = false;

  Map<String, dynamic>? _certificate;
  String? _error;

  @override
  void initState() {
    super.initState();

    if (widget.certificateNumber != null) {
      _controller.text = widget.certificateNumber!;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _verifyCertificate();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _scanQrCode() async {
    final scannedValue = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        bool handled = false;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.72,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 15),
                  Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Scan Certificate QR Code',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text('Position the QR code inside the frame.'),
                  const SizedBox(height: 20),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: MobileScanner(
                          onDetect: (capture) {
                            if (handled) return;

                            final barcodes = capture.barcodes;

                            if (barcodes.isEmpty) return;

                            final value = barcodes.first.rawValue?.trim();

                            if (value == null || value.isEmpty) {
                              return;
                            }

                            handled = true;

                            Navigator.of(sheetContext).pop(value);
                          },
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Keep the camera steady until the code is detected.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (!mounted || scannedValue == null) return;

    _controller.text = scannedValue;
    await _verifyCertificate();
  }

  Future<void> _verifyCertificate() async {
    final number = _controller.text.trim();

    if (number.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a certificate number.')),
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _searched = false;
      _certificate = null;
      _error = null;
    });

    try {
      final result = await CertificateVerificationService.instance
          .verifyCertificate(number);

      if (!mounted) return;

      setState(() {
        _certificate = result;
        _searched = true;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _searched = true;
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Certificate'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 15),

              Icon(Icons.verified_outlined, size: 75, color: AppColors.primary),

              const SizedBox(height: 16),

              const Text(
                'Certificate Verification',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              Text(
                'Verify the authenticity of an Event.Go certificate by scanning its QR code or entering its number.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 28),

              SizedBox(
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _scanQrCode,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan Certificate QR Code'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('OR ENTER MANUALLY'),
                  ),
                  Expanded(child: Divider()),
                ],
              ),

              const SizedBox(height: 22),

              TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Certificate Number',
                  hintText: 'EVG-XXXXXXXX',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _verifyCertificate(),
              ),

              const SizedBox(height: 16),

              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _verifyCertificate,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  icon: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.search),
                  label: Text(_loading ? 'Verifying...' : 'Verify Certificate'),
                ),
              ),

              if (_searched) ...[
                const SizedBox(height: 25),
                if (_error != null)
                  _buildError()
                else if (_certificate == null)
                  _buildNotFound()
                else
                  _buildResult(_certificate!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResult(Map<String, dynamic> certificate) {
    final status = certificate['status']?.toString().toLowerCase() ?? '';

    final isValid = status == 'issued';

    final issuedAt = DateTime.tryParse(
      certificate['issued_at']?.toString() ?? '',
    );

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isValid ? Colors.green : Colors.red,
          width: 1.3,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Icon(
                isValid ? Icons.verified : Icons.cancel_outlined,
                size: 55,
                color: isValid ? Colors.green : Colors.red,
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                isValid ? 'Genuine Certificate' : 'Certificate Revoked',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: isValid ? Colors.green : Colors.red,
                ),
              ),
            ),
            const Divider(height: 30),
            _detail('Certificate Number', certificate['certificate_number']),
            _detail('Participant', certificate['attendee_name']),
            _detail('Event', certificate['event_title']),
            _detail('Certificate Type', certificate['certificate_type']),
            _detail('Status', status.toUpperCase()),
            _detail(
              'Issued On',
              issuedAt == null
                  ? 'Not available'
                  : '${issuedAt.day.toString().padLeft(2, '0')}/'
                        '${issuedAt.month.toString().padLeft(2, '0')}/'
                        '${issuedAt.year}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(
            value?.toString() ?? 'Not available',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildNotFound() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.search_off, color: Colors.orange, size: 50),
            SizedBox(height: 10),
            Text(
              'Certificate Not Found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 6),
            Text(
              'No certificate matches this number. Please check the number and try again.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 45),
            const SizedBox(height: 10),
            const Text(
              'Verification Failed',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              _error ?? 'Something went wrong.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
