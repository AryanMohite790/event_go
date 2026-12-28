import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/community_model.dart';
import '../services/community_service.dart';

class EditCommunityScreen extends StatefulWidget {
  final CommunityModel community;
  final String currentUserId;

  const EditCommunityScreen({
    super.key,
    required this.community,
    required this.currentUserId,
  });

  @override
  State<EditCommunityScreen> createState() => _EditCommunityScreenState();
}

class _EditCommunityScreenState extends State<EditCommunityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  final List<String> _categories = [
    'Education',
    'Technology',
    'Sports',
    'Entertainment',
    'Business',
    'Social',
    'Other',
  ];

  late String _selectedCategory;
  late bool _isPublic;

  XFile? _newCoverImage;
  bool _isLoading = false;

  static const Color _primary = Color(0xFFF04465);
  static const Color _fieldText = Color(0xFF35232A);
  static const Color _fieldHint = Color(0xFF806C73);

  @override
  void initState() {
    super.initState();

    _nameController.text = widget.community.name;
    _descriptionController.text = widget.community.description;

    _selectedCategory = _categories.contains(widget.community.category)
        ? widget.community.category
        : 'Other';

    _isPublic = widget.community.isPublic;
  }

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image must be smaller than 5 MB.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final extension = image.path.split('.').last.toLowerCase();

      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select JPG, PNG or WebP image.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() => _newCoverImage = image);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to select image: $e')));
    }
  }

  Future<void> _saveChanges() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    if (widget.currentUserId != widget.community.creatorUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only the community creator can edit it.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final updatedCommunity = widget.community.copyWith(
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        isPublic: _isPublic,
      );

      final success = await CommunityService.instance.updateCommunity(
        communityId: widget.community.communityId,
        creatorUserId: widget.currentUserId,
        updatedCommunity: updatedCommunity,
        coverImage: _newCoverImage,
      );

      if (!success) {
        throw Exception(
          'Community could not be updated. Please check your permissions.',
        );
      }

      final savedCommunity = await CommunityService.instance.getCommunityById(
        widget.community.communityId,
      );

      if (!mounted) return;

      if (savedCommunity == null) {
        throw Exception('Updated community could not be loaded.');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Community updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, savedCommunity);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update community: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        label,
        style: const TextStyle(
          color: _fieldText,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  InputDecoration _decoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _fieldHint),
      prefixIcon: Icon(icon, color: _primary),
      filled: true,
      fillColor: const Color(0xFFFFF0F3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFF3DDE3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      counterStyle: const TextStyle(color: _fieldHint),
    );
  }

  Widget _buildCoverPreview() {
    final hasNewImage = _newCoverImage != null;
    final hasOldImage = widget.community.coverImageUrl.isNotEmpty;

    return GestureDetector(
      onTap: _isLoading ? null : _pickCoverImage,
      child: Container(
        height: 185,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0F3),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF3DDE3)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasNewImage)
              Image.file(File(_newCoverImage!.path), fit: BoxFit.cover)
            else if (hasOldImage)
              Image.network(
                widget.community.coverImageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _coverPlaceholder(),
              )
            else
              _coverPlaceholder(),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: FilledButton.icon(
                  onPressed: _isLoading ? null : _pickCoverImage,
                  icon: const Icon(Icons.edit, size: 17),
                  label: Text(
                    hasNewImage || hasOldImage
                        ? 'Change cover'
                        : 'Add cover image',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.7),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coverPlaceholder() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_photo_alternate_outlined,
          size: 42,
          color: Color(0xFFF04465),
        ),
        SizedBox(height: 10),
        Text(
          'Add Community Cover',
          style: TextStyle(
            color: _fieldText,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 5),
        Text(
          'JPG, PNG or WebP • Maximum 5 MB',
          style: TextStyle(color: _fieldHint, fontSize: 12),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit Community')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLabel('Community Cover Image'),
                _buildCoverPreview(),
                const SizedBox(height: 24),
                _buildLabel('Community Name'),
                TextFormField(
                  controller: _nameController,
                  enabled: !_isLoading,
                  style: const TextStyle(
                    color: _fieldText,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  cursorColor: _primary,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 60,
                  decoration: _decoration(
                    'Enter community name',
                    Icons.groups_outlined,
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
                  style: const TextStyle(
                    color: _fieldText,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  cursorColor: _primary,
                  maxLines: 4,
                  maxLength: 300,
                  decoration: _decoration(
                    'Describe your community',
                    Icons.description_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                _buildLabel('Community Category'),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  style: const TextStyle(
                    color: _fieldText,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  dropdownColor: Colors.white,
                  iconEnabledColor: _primary,
                  decoration: _decoration(
                    'Select category',
                    Icons.category_outlined,
                  ),
                  items: _categories.map((category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Text(
                        category,
                        style: const TextStyle(color: _fieldText),
                      ),
                    );
                  }).toList(),
                  onChanged: _isLoading
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _selectedCategory = value);
                          }
                        },
                ),
                const SizedBox(height: 24),
                _buildLabel('Community Privacy'),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFF3DDE3)),
                  ),
                  child: SwitchListTile(
                    value: _isPublic,
                    activeThumbColor: _primary,
                    title: Text(
                      _isPublic ? 'Public Community' : 'Private Community',
                      style: const TextStyle(
                        color: _fieldText,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      _isPublic
                          ? 'Anyone can join this community directly.'
                          : 'People must request to join. You control approval.',
                      style: const TextStyle(color: _fieldHint),
                    ),
                    secondary: const Icon(
                      Icons.public,
                      color: _primary,
                      size: 28,
                    ),
                    onChanged: _isLoading
                        ? null
                        : (value) {
                            setState(() => _isPublic = value);
                          },
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveChanges,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Save Changes',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
