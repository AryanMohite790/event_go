import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/community_model.dart';
import '../services/community_service.dart';

class CreateCommunityScreen extends StatefulWidget {
  final String currentUserId;

  const CreateCommunityScreen({super.key, required this.currentUserId});

  @override
  State<CreateCommunityScreen> createState() => _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends State<CreateCommunityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  String _selectedCategory = 'Education';
  bool _isPublic = true;
  bool _isLoading = false;

  XFile? _selectedCoverImage;

  final List<String> _categories = [
    'Education',
    'Technology',
    'Sports',
    'Entertainment',
    'Business',
    'Social',
    'Other',
  ];

  static const Color primary = Color(0xFFF04465);

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    if (_isLoading) return;

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );

      if (image == null || !mounted) return;

      final file = File(image.path);
      final size = await file.length();

      if (size > 5 * 1024 * 1024) {
        _showMessage('Image must be smaller than 5 MB.');
        return;
      }

      final extension = image.path.split('.').last.toLowerCase();

      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        _showMessage('Please select JPG, PNG or WebP image.');
        return;
      }

      setState(() => _selectedCoverImage = image);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to select image: $e');
    }
  }

  Future<void> _createCommunity() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final CommunityModel community = await CommunityService.instance
          .createCommunity(
            creatorUserId: widget.currentUserId,
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim(),
            category: _selectedCategory,
            isPublic: _isPublic,
            coverImage: _selectedCoverImage,
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Community created successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, community);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to create community: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  InputDecoration _decoration(String hint, IconData icon, ColorScheme colors) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outlineVariant),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: colors.onSurfaceVariant),
      prefixIcon: Icon(icon, color: primary),
      filled: true,
      fillColor: colors.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primary, width: 1.7),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      counterStyle: TextStyle(color: colors.onSurfaceVariant),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFBE3158), Color(0xFFF04465), Color(0xFFFF8498)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.groups_rounded, color: Colors.white, size: 38),
          SizedBox(height: 16),
          Text(
            'Build Your Community',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Bring people together around shared interests and experiences.',
            style: TextStyle(color: Colors.white, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverPicker(ColorScheme colors) {
    return GestureDetector(
      onTap: _isLoading ? null : _pickCoverImage,
      child: Container(
        height: 185,
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: _selectedCoverImage == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 42,
                    color: primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Add Community Cover',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'JPG, PNG or WebP • Maximum 5 MB',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(_selectedCoverImage!.path),
                    fit: BoxFit.cover,
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: IconButton.filled(
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _selectedCoverImage = null;
                              });
                            },
                      icon: const Icon(Icons.close),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: FilledButton.icon(
                      onPressed: _isLoading ? null : _pickCoverImage,
                      icon: const Icon(Icons.edit, size: 17),
                      label: const Text('Change cover'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPrivacyCard(ColorScheme colors) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: SwitchListTile(
        value: _isPublic,
        activeThumbColor: primary,
        title: Text(
          _isPublic ? 'Public Community' : 'Private Community',
          style: TextStyle(
            color: colors.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          _isPublic
              ? 'Anyone can join this community directly.'
              : 'People must request to join. You control approval.',
          style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
        ),
        secondary: Icon(
          _isPublic ? Icons.public : Icons.lock_outline,
          color: primary,
          size: 28,
        ),
        onChanged: _isLoading
            ? null
            : (value) {
                setState(() => _isPublic = value);
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'Create Community',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildIntroCard(),

                  const SizedBox(height: 26),

                  _buildLabel('Community Cover Image'),
                  _buildCoverPicker(colors),

                  const SizedBox(height: 24),

                  _buildLabel('Community Name'),
                  TextFormField(
                    controller: _nameController,
                    enabled: !_isLoading,
                    style: TextStyle(color: colors.onSurface),
                    cursorColor: primary,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    decoration: _decoration(
                      'Enter community name',
                      Icons.groups_outlined,
                      colors,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Community name is required';
                      }

                      if (value.trim().length < 3) {
                        return 'Name must contain at least 3 characters';
                      }

                      if (value.trim().length > 60) {
                        return 'Name cannot exceed 60 characters';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 18),

                  _buildLabel('Description'),
                  TextFormField(
                    controller: _descriptionController,
                    enabled: !_isLoading,
                    style: TextStyle(color: colors.onSurface),
                    cursorColor: primary,
                    maxLines: 4,
                    maxLength: 300,
                    decoration: _decoration(
                      'Describe your community',
                      Icons.description_outlined,
                      colors,
                    ),
                  ),

                  const SizedBox(height: 18),

                  _buildLabel('Community Category'),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    dropdownColor: colors.surface,
                    style: TextStyle(color: colors.onSurface, fontSize: 15),
                    decoration: _decoration(
                      'Select category',
                      Icons.category_outlined,
                      colors,
                    ),
                    items: _categories.map((category) {
                      return DropdownMenuItem(
                        value: category,
                        child: Text(
                          category,
                          style: TextStyle(color: colors.onSurface),
                        ),
                      );
                    }).toList(),
                    onChanged: _isLoading
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() {
                                _selectedCategory = value;
                              });
                            }
                          },
                  ),

                  const SizedBox(height: 24),

                  _buildLabel('Community Privacy'),
                  _buildPrivacyCard(colors),

                  const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _createCommunity,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: primary.withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 23,
                              width: 23,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              'Create Community',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
