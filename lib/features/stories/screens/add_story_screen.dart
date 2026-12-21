import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../services/story_service.dart';

class AddStoryScreen extends StatefulWidget {
  final String currentEvgId;

  const AddStoryScreen({super.key, required this.currentEvgId});

  @override
  State<AddStoryScreen> createState() => _AddStoryScreenState();
}

class _AddStoryScreenState extends State<AddStoryScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();

  XFile? _selectedFile;
  String _mediaType = 'image';

  VideoPlayerController? _videoController;

  bool _uploading = false;
  bool _loadingVideo = false;

  Future<void> _pickImage() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );

      if (file == null || !mounted) return;

      await _setSelectedFile(file, 'image');
    } catch (e) {
      _showMessage('Unable to select image: $e');
    }
  }

  Future<void> _pickVideo() async {
    try {
      final file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );

      if (file == null || !mounted) return;

      await _setSelectedFile(file, 'video');
    } catch (e) {
      _showMessage('Unable to select video: $e');
    }
  }

  Future<void> _setSelectedFile(XFile file, String type) async {
    await _videoController?.dispose();
    _videoController = null;

    if (!mounted) return;

    setState(() {
      _selectedFile = file;
      _mediaType = type;
      _loadingVideo = type == 'video';
    });

    if (type == 'video') {
      try {
        final controller = VideoPlayerController.file(File(file.path));

        await controller.initialize();

        if (!mounted) {
          await controller.dispose();
          return;
        }

        controller.setLooping(true);

        setState(() {
          _videoController = controller;
          _loadingVideo = false;
        });

        await controller.play();
      } catch (e) {
        if (!mounted) return;

        setState(() {
          _loadingVideo = false;
          _selectedFile = null;
        });

        _showMessage('Unable to preview video: $e');
      }
    }
  }

  Future<void> _uploadStory() async {
    if (_selectedFile == null || _uploading) return;

    setState(() => _uploading = true);

    try {
      await StoryService.instance.uploadStory(
        evgId: widget.currentEvgId,
        file: _selectedFile!,
        mediaType: _mediaType,
        caption: _captionController.text,
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      _showMessage('Story upload failed: $e');
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _captionController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Create Story'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: Center(child: _buildPreview())),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Color(0xFF171717),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Choose your media',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _uploading ? null : _pickImage,
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('Photo'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _uploading ? null : _pickVideo,
                          icon: const Icon(Icons.videocam_outlined),
                          label: const Text('Video'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _captionController,
                    maxLength: 150,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Write a caption...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      counterStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.08),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          _selectedFile == null || _uploading || _loadingVideo
                          ? null
                          : _uploadStory,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF04465),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _uploading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Share Story',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    if (_selectedFile == null) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            color: Colors.white54,
            size: 65,
          ),
          SizedBox(height: 12),
          Text(
            'Select a photo or video',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      );
    }

    if (_loadingVideo) {
      return const CircularProgressIndicator(color: Colors.white);
    }

    if (_mediaType == 'video') {
      final controller = _videoController;

      if (controller == null || !controller.value.isInitialized) {
        return const CircularProgressIndicator(color: Colors.white);
      }

      return AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: VideoPlayer(controller),
      );
    }

    return Image.file(
      File(_selectedFile!.path),
      fit: BoxFit.contain,
      width: double.infinity,
    );
  }
}
