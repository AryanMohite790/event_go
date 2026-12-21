import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/certificate_template_model.dart';
import '../services/certificate_template_service.dart';

class CertificateDesignerScreen extends StatefulWidget {
  final String eventId;
  final String eventTitle;
  final CertificateTemplateModel? existingTemplate;

  const CertificateDesignerScreen({
    super.key,
    required this.eventId,
    required this.eventTitle,
    this.existingTemplate,
  });

  @override
  State<CertificateDesignerScreen> createState() =>
      _CertificateDesignerScreenState();
}

class _CertificateDesignerScreenState extends State<CertificateDesignerScreen> {
  final _nameController = TextEditingController();

  File? _selectedImage;
  String? _imagePath;
  String? _signedImageUrl;

  bool _loadingImage = false;
  bool _saving = false;

  String _selectedField = 'participant_name';

  final Map<String, Map<String, dynamic>> _fields = {
    'participant_name': {
      'x': 0.50,
      'y': 0.43,
      'fontSize': 28.0,
      'color': '#172554',
      'alignment': 'center',
    },
    'event_name': {
      'x': 0.50,
      'y': 0.58,
      'fontSize': 22.0,
      'color': '#172554',
      'alignment': 'center',
    },
    'event_date': {
      'x': 0.50,
      'y': 0.70,
      'fontSize': 16.0,
      'color': '#64748B',
      'alignment': 'center',
    },
    'certificate_number': {
      'x': 0.50,
      'y': 0.90,
      'fontSize': 11.0,
      'color': '#64748B',
      'alignment': 'center',
    },
  };

  static const Map<String, String> _fieldLabels = {
    'participant_name': 'Participant Name',
    'event_name': 'Event Name',
    'event_date': 'Event Date',
    'certificate_number': 'Certificate Number',
  };

  static const Map<String, Color> _colors = {
    'Dark Navy': Color(0xFF172554),
    'Black': Color(0xFF000000),
    'White': Color(0xFFFFFFFF),
    'Coral': Color(0xFFF04465),
    'Gold': Color(0xFFD4A64A),
    'Purple': Color(0xFF5B3A78),
    'Grey': Color(0xFF64748B),
  };

  @override
  void initState() {
    super.initState();

    final existing = widget.existingTemplate;

    if (existing != null) {
      _nameController.text = existing.templateName;
      _imagePath = existing.imagePath;

      final savedFields = existing.fieldConfig['fields'];

      if (savedFields is Map) {
        for (final entry in savedFields.entries) {
          final key = entry.key.toString();
          final value = entry.value;

          if (_fields.containsKey(key) && value is Map) {
            _fields[key]!.addAll(Map<String, dynamic>.from(value));
          }
        }
      }

      _loadExistingImage();
    } else {
      _nameController.text = 'My Certificate';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingImage() async {
    if (_imagePath == null || _imagePath!.isEmpty) return;

    setState(() => _loadingImage = true);

    try {
      final url = await CertificateTemplateService.instance.getTemplateImageUrl(
        _imagePath!,
      );

      if (!mounted) return;

      setState(() {
        _signedImageUrl = url;
        _loadingImage = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _loadingImage = false);
      _showMessage('Could not load template image: $error');
    }
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();

      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (picked == null) return;

      final file = File(picked.path);
      final size = await file.length();

      if (size > 5 * 1024 * 1024) {
        _showMessage('Image must be smaller than 5 MB.');
        return;
      }

      final extension = picked.path.split('.').last.toLowerCase();

      if (!['jpg', 'jpeg', 'png'].contains(extension)) {
        _showMessage('Please select a JPG or PNG image.');
        return;
      }

      setState(() {
        _selectedImage = file;
        _signedImageUrl = null;
        _imagePath = null;
      });
    } catch (error) {
      _showMessage('Could not select image: $error');
    }
  }

  void _updatePosition(String field, Offset delta, Size previewSize) {
    if (previewSize.width <= 0 || previewSize.height <= 0) return;

    setState(() {
      final config = _fields[field]!;

      final x = (config['x'] as num).toDouble() + delta.dx / previewSize.width;

      final y = (config['y'] as num).toDouble() + delta.dy / previewSize.height;

      config['x'] = x.clamp(0.03, 0.97);
      config['y'] = y.clamp(0.03, 0.97);
    });
  }

  void _updateFontSize(double value) {
    setState(() {
      _fields[_selectedField]!['fontSize'] = value;
    });
  }

  void _updateColor(String value) {
    setState(() {
      _fields[_selectedField]!['color'] = value;
    });
  }

  void _updateAlignment(String value) {
    setState(() {
      _fields[_selectedField]!['alignment'] = value;
    });
  }

  Color _parseColor(String value) {
    try {
      final hex = value.replaceFirst('#', '');

      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return Colors.black;
    }
  }

  String _previewText(String field) {
    switch (field) {
      case 'participant_name':
        return 'Participant Name';

      case 'event_name':
        return widget.eventTitle;

      case 'event_date':
        return _formatDate(DateTime.now());

      case 'certificate_number':
        return 'EVG-CERTIFICATE-NUMBER';

      default:
        return '';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Future<void> _saveTemplate() async {
    if (_saving) return;

    final templateName = _nameController.text.trim();

    if (templateName.isEmpty) {
      _showMessage('Please enter a template name.');
      return;
    }

    if (_selectedImage == null && (_imagePath == null || _imagePath!.isEmpty)) {
      _showMessage('Please upload a certificate background image.');
      return;
    }

    setState(() => _saving = true);

    try {
      String imagePath;

      if (_selectedImage != null) {
        imagePath = await CertificateTemplateService.instance
            .uploadTemplateImage(
              eventId: widget.eventId,
              imageFile: _selectedImage!,
            );
      } else {
        imagePath = _imagePath!;
      }

      final fieldConfig = {
        'version': 1,
        'canvas': 'landscape',
        'fields': _fields.map(
          (key, value) => MapEntry(key, Map<String, dynamic>.from(value)),
        ),
      };

      await CertificateTemplateService.instance.saveTemplate(
        templateId: widget.existingTemplate?.templateId,
        eventId: widget.eventId,
        templateName: templateName,
        imagePath: imagePath,
        fieldConfig: fieldConfig,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Certificate template saved successfully.'),
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      _showMessage('Could not save template: $error');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildPreview() {
    return AspectRatio(
      aspectRatio: 1.414,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final previewSize = Size(constraints.maxWidth, constraints.maxHeight);

          return Stack(
            fit: StackFit.expand,
            children: [
              if (_selectedImage != null)
                Image.file(_selectedImage!, fit: BoxFit.fill)
              else if (_signedImageUrl != null)
                Image.network(
                  _signedImageUrl!,
                  fit: BoxFit.fill,
                  errorBuilder: (_, __, ___) => _emptyBackground(),
                )
              else
                _emptyBackground(),

              if (_loadingImage)
                const Center(child: CircularProgressIndicator()),

              ..._fields.entries.map((entry) {
                final field = entry.key;
                final config = entry.value;

                final x = (config['x'] as num).toDouble();
                final y = (config['y'] as num).toDouble();

                final fontSize = (config['fontSize'] as num).toDouble();

                final color = _parseColor(config['color'].toString());

                final alignment = config['alignment'].toString();

                final isSelected = field == _selectedField;

                return Positioned(
                  left: x * previewSize.width,
                  top: y * previewSize.height,
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, -0.5),
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _selectedField = field);
                      },
                      onPanStart: (_) {
                        setState(() => _selectedField = field);
                      },
                      onPanUpdate: (details) {
                        _updatePosition(field, details.delta, previewSize);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isSelected
                                ? Colors.blue
                                : Colors.transparent,
                            width: 1.5,
                          ),
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.75)
                              : Colors.transparent,
                        ),
                        child: Text(
                          _previewText(field),
                          textAlign: alignment == 'left'
                              ? TextAlign.left
                              : alignment == 'right'
                              ? TextAlign.right
                              : TextAlign.center,
                          style: TextStyle(
                            fontSize: fontSize,
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _emptyBackground() {
    return Container(
      color: Colors.grey.shade200,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_outlined, size: 45, color: Colors.grey),
            SizedBox(height: 8),
            Text('Upload a certificate background'),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldSelector() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedField,
      decoration: const InputDecoration(
        labelText: 'Select field to edit',
        border: OutlineInputBorder(),
      ),
      items: _fieldLabels.entries.map((entry) {
        return DropdownMenuItem(value: entry.key, child: Text(entry.value));
      }).toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() => _selectedField = value);
        }
      },
    );
  }

  Widget _buildDesignControls() {
    final config = _fields[_selectedField]!;

    final fontSize = (config['fontSize'] as num).toDouble();
    final selectedColor = config['color'].toString();
    final selectedAlignment = config['alignment'].toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Customize selected field',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 14),
            _buildFieldSelector(),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('Font size'),
                const Spacer(),
                Text('${fontSize.toStringAsFixed(0)} px'),
              ],
            ),
            Slider(
              value: fontSize.clamp(12.0, 48.0),
              min: 12,
              max: 48,
              divisions: 36,
              onChanged: _updateFontSize,
            ),
            const SizedBox(height: 8),
            const Text(
              'Font color',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: _colors.entries.map((entry) {
                final hex =
                    '#${entry.value.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

                return GestureDetector(
                  onTap: () => _updateColor(hex),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: entry.value,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selectedColor == hex
                            ? Colors.blue
                            : Colors.grey.shade400,
                        width: selectedColor == hex ? 3 : 1,
                      ),
                    ),
                    child: selectedColor == hex
                        ? const Icon(Icons.check, size: 17, color: Colors.white)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Alignment',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'left',
                  icon: Icon(Icons.format_align_left),
                ),
                ButtonSegment(
                  value: 'center',
                  icon: Icon(Icons.format_align_center),
                ),
                ButtonSegment(
                  value: 'right',
                  icon: Icon(Icons.format_align_right),
                ),
              ],
              selected: {selectedAlignment},
              onSelectionChanged: (values) {
                if (values.isNotEmpty) {
                  _updateAlignment(values.first);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Certificate Designer'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Template name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.edit_outlined),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickImage,
              icon: const Icon(Icons.upload_file),
              label: const Text('Upload JPG / PNG Background'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Certificate layout',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            _buildPreview(),
            const SizedBox(height: 8),
            Text(
              'Tap a field to select it. Drag it to change its position.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 18),
            _buildDesignControls(),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _saving ? null : _saveTemplate,
                icon: _saving
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Saving template...' : 'Save Template'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
