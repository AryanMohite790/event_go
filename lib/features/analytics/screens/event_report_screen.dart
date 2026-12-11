import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../services/report_service.dart';
import 'share_report_screen.dart';

class EventReportScreen extends StatefulWidget {
  final String eventId;

  const EventReportScreen({
    super.key,
    required this.eventId,
  });

  @override
  State<EventReportScreen> createState() => _EventReportScreenState();
}

class _EventReportScreenState extends State<EventReportScreen> {
  bool _isGenerating = false;
  String? _reportPath;

  Future<void> _generateReport() async {
    setState(() {
      _isGenerating = true;
      _reportPath = null;
    });

    try {
      final file = await ReportService.instance.generateEventReport(
        widget.eventId,
      );

      if (!mounted) return;

      setState(() {
        _reportPath = file.path;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF report generated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Report generation failed: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  Future<void> _copyPath() async {
    if (_reportPath == null) return;

    await Clipboard.setData(
      ClipboardData(text: _reportPath!),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('File location copied!'),
      ),
    );
  }

  Future<void> _shareReport() async {
    if (_reportPath == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShareReportScreen(
          filePath: _reportPath!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Reports'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.picture_as_pdf_rounded,
                  size: 75,
                  color: Color(0xFF4F46E5),
                ),
                SizedBox(height: 15),
                Text(
                  'Event Attendance Report',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Generate a PDF containing event details, '
                  'registration statistics and attendee information.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _isGenerating ? null : _generateReport,
              icon: _isGenerating
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_rounded),
              label: Text(
                _isGenerating ? 'Generating Report...' : 'Generate PDF Report',
              ),
            ),
          ),
          if (_reportPath != null) ...[
            const SizedBox(height: 25),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: Colors.green,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Report Generated Successfully',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'Saved file location:',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(_reportPath!),
                    const SizedBox(height: 15),
                    OutlinedButton.icon(
                      onPressed: _copyPath,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy File Location'),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _shareReport,
                        icon: const Icon(Icons.share),
                        label: const Text('Share PDF Report'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
