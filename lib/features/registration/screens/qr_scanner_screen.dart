import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../profile/services/user_profile_service.dart';
import '../services/ticket_service.dart';

class QrScannerScreen extends StatefulWidget {
  final String eventId;

  const QrScannerScreen({super.key, required this.eventId});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();

  bool _isProcessing = false;

  Future<String> _getCurrentEvgId() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    return UserProfileService.instance.getEvgId(user.id);
  }

  Future<void> _processCode(String code) async {
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    try {
      await _controller.stop();

      String title = 'Invalid Ticket';
      String message = 'This QR code is not valid.';
      bool success = false;

      String ticketId = code.trim();

      // Support EVENTGO|TKT-... QR format.
      if (ticketId.startsWith('EVENTGO|')) {
        final parts = ticketId.split('|');

        if (parts.length == 2) {
          ticketId = parts[1].trim();
        } else {
          ticketId = '';
        }
      }

      if (!ticketId.startsWith('TKT-')) {
        title = 'Invalid QR Code';
        message = 'Please scan a valid Event.Go ticket.';
      } else {
        // The secure database RPC performs all ticket,
        // registration, event and staff-permission checks.
        // Do not fetch ticket or registration directly here:
        // staff may not have SELECT access under RLS.
        final scannerEvgId = await _getCurrentEvgId();

        final checkedIn = await TicketService.instance.checkInTicket(
          ticketId,
          widget.eventId,
          scannedByUserId: scannerEvgId,
        );

        if (checkedIn) {
          success = true;
          title = 'Check-In Successful!';
          message = 'The attendee has been checked in successfully.';
        } else {
          title = 'Check-In Failed';
          message =
              'This ticket could not be checked in. It may already be used, '
              'cancelled, or belong to another event.';
        }
      }

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(
            success ? Icons.check_circle : Icons.error,
            size: 48,
            color: success ? Colors.green : Colors.red,
          ),
          title: Text(title),
          content: Text(message, textAlign: TextAlign.center),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Scan Next Ticket'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.error, size: 48, color: Colors.red),
          title: const Text('Check-In Error'),
          content: Text(e.toString(), textAlign: TextAlign.center),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);

        try {
          await _controller.start();
        } catch (_) {
          // Scanner may no longer be available.
        }
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing || capture.barcodes.isEmpty) return;

    final code = capture.barcodes.first.rawValue;

    if (code != null && code.trim().isNotEmpty) {
      _processCode(code);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Check-In Scanner'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(Icons.flash_on),
            tooltip: 'Toggle Flash',
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 20),
          const Text(
            'Scan Attendee Ticket',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Place the attendee QR code inside the scanner area.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code_scanner, color: Color(0xFF4F46E5)),
                SizedBox(width: 10),
                Text(
                  'Event.Go Secure Check-In',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
