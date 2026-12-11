import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

class ShareReportScreen extends StatefulWidget {
  final String filePath;

  const ShareReportScreen({
    super.key,
    required this.filePath,
  });

  @override
  State<ShareReportScreen> createState() => _ShareReportScreenState();
}

class _ShareReportScreenState extends State<ShareReportScreen> {
  bool _isSharing = false;

  Future<void> _shareReport() async {
    setState(() {
      _isSharing = true;
    });

    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'Event.Go Attendance Report',
          text: 'Here is the Event.Go event attendance report.',
          files: [
            XFile(widget.filePath),
          ],
        ),
      );

      if (!mounted) return;

      if (result.status == ShareResultStatus.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report shared successfully!'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to share report: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Report'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.picture_as_pdf,
                size: 85,
                color: Colors.indigo,
              ),
              const SizedBox(height: 20),
              const Text(
                'Your PDF Report is Ready',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Share your event attendance report with others.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _isSharing ? null : _shareReport,
                  icon: _isSharing
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.share),
                  label: Text(
                    _isSharing ? 'Sharing...' : 'Share PDF Report',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
