import 'package:flutter/material.dart';

import '../models/certificate_template_model.dart';
import '../services/certificate_template_service.dart';
import 'certificate_designer_screen.dart';

class CertificateTemplatesScreen extends StatefulWidget {
  final String eventId;
  final String eventTitle;

  const CertificateTemplatesScreen({
    super.key,
    required this.eventId,
    required this.eventTitle,
  });

  @override
  State<CertificateTemplatesScreen> createState() =>
      _CertificateTemplatesScreenState();
}

class _CertificateTemplatesScreenState
    extends State<CertificateTemplatesScreen> {
  bool _loading = true;
  String? _error;
  List<CertificateTemplateModel> _templates = [];

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final templates = await CertificateTemplateService.instance
          .getTemplatesByEvent(widget.eventId);

      if (!mounted) return;

      setState(() {
        _templates = templates;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openDesigner({CertificateTemplateModel? template}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CertificateDesignerScreen(
          eventId: widget.eventId,
          eventTitle: widget.eventTitle,
          existingTemplate: template,
        ),
      ),
    );

    if (result == true && mounted) {
      await _loadTemplates();
    }
  }

  Future<void> _deleteTemplate(CertificateTemplateModel template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete template?'),
        content: Text(
          'Are you sure you want to delete "${template.templateName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await CertificateTemplateService.instance.deleteTemplate(
        template.templateId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Template deleted successfully.')),
      );

      await _loadTemplates();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete template: $error')),
      );
    }
  }

  Widget _buildTemplateCard(CertificateTemplateModel template) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<String>(
            future: CertificateTemplateService.instance.getTemplateImageUrl(
              template.imagePath,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Container(
                  height: 160,
                  alignment: Alignment.center,
                  color: Colors.grey.shade100,
                  child: const CircularProgressIndicator(),
                );
              }

              if (!snapshot.hasData || snapshot.hasError) {
                return Container(
                  height: 160,
                  alignment: Alignment.center,
                  color: Colors.grey.shade100,
                  child: const Icon(
                    Icons.image_not_supported_outlined,
                    size: 45,
                    color: Colors.grey,
                  ),
                );
              }

              return Image.network(
                snapshot.data!,
                width: double.infinity,
                height: 160,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) {
                  return Container(
                    height: 160,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined, size: 40),
                  );
                },
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        template.templateName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        template.isActive ? 'Active template' : 'Inactive',
                        style: TextStyle(
                          color: template.isActive ? Colors.green : Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit template',
                  onPressed: () => _openDesigner(template: template),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete template',
                  onPressed: () => _deleteTemplate(template),
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 45, color: Colors.red),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadTemplates,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_templates.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.workspace_premium_outlined,
                size: 65,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 15),
              const Text(
                'No custom templates yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Create a certificate design using your own background.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => _openDesigner(),
                icon: const Icon(Icons.add),
                label: const Text('Create Template'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTemplates,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${_templates.length} saved template(s)',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          ..._templates.map(_buildTemplateCard),
          const SizedBox(height: 85),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Certificate Templates'),
        centerTitle: true,
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDesigner(),
        icon: const Icon(Icons.add),
        label: const Text('New Template'),
      ),
    );
  }
}
