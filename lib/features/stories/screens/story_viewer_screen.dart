import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/story_model.dart';
import '../services/story_service.dart';

class StoryViewerScreen extends StatefulWidget {
  final StoryGroup storyGroup;
  final String currentEvgId;

  const StoryViewerScreen({
    super.key,
    required this.storyGroup,
    required this.currentEvgId,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  int _currentIndex = 0;

  VideoPlayerController? _videoController;
  Timer? _imageTimer;

  int _viewCount = 0;
  bool _loading = true;
  bool _paused = false;
  bool _deleting = false;

  static const Duration _imageDuration = Duration(seconds: 5);

  List<StoryModel> get _stories => widget.storyGroup.stories;

  StoryModel get _currentStory => _stories[_currentIndex];

  bool get _isOwner => widget.storyGroup.userId == widget.currentEvgId;

  @override
  void initState() {
    super.initState();
    _loadStory();
  }

  Future<void> _loadStory() async {
    _imageTimer?.cancel();

    final oldController = _videoController;
    _videoController = null;

    if (oldController != null) {
      oldController.removeListener(_videoListener);
      await oldController.dispose();
    }

    if (!mounted) return;

    setState(() {
      _loading = true;
      _paused = false;
      _viewCount = 0;
    });

    final story = _currentStory;

    try {
      if (!_isOwner) {
        await StoryService.instance.recordStoryView(
          storyId: story.id,
          viewerEvgId: widget.currentEvgId,
        );
      }

      if (_isOwner) {
        final count = await StoryService.instance.getStoryViewCount(story.id);

        if (mounted) {
          _viewCount = count;
        }
      }

      if (story.isVideo) {
        final controller = VideoPlayerController.networkUrl(
          Uri.parse(story.signedUrl),
        );

        await controller.initialize();

        if (!mounted) {
          await controller.dispose();
          return;
        }

        controller.addListener(_videoListener);
        _videoController = controller;

        await controller.play();
      } else {
        _startImageTimer();
      }

      if (mounted) {
        setState(() => _loading = false);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to load story: $e')));
    }
  }

  void _startImageTimer() {
    _imageTimer?.cancel();

    if (_paused) return;

    _imageTimer = Timer(_imageDuration, _nextStory);
  }

  void _videoListener() {
    final controller = _videoController;

    if (!mounted || controller == null) return;

    if (controller.value.hasError) {
      _nextStory();
      return;
    }

    if (controller.value.isInitialized &&
        controller.value.duration > Duration.zero &&
        controller.value.position >= controller.value.duration) {
      _nextStory();
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _nextStory() {
    if (!mounted) return;

    if (_currentIndex < _stories.length - 1) {
      setState(() => _currentIndex++);
      _loadStory();
    } else {
      Navigator.pop(context);
    }
  }

  void _previousStory() {
    if (!mounted) return;

    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _loadStory();
    } else {
      _loadStory();
    }
  }

  void _togglePause() {
    if (_loading) return;

    setState(() => _paused = !_paused);

    if (_currentStory.isVideo) {
      final controller = _videoController;

      if (controller == null) return;

      if (_paused) {
        controller.pause();
      } else {
        controller.play();
      }
    } else {
      if (_paused) {
        _imageTimer?.cancel();
      } else {
        _startImageTimer();
      }
    }
  }

  Future<void> _deleteStory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete story?'),
        content: const Text('This story will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _deleting = true);

    try {
      await StoryService.instance.deleteStory(_currentStory.id);

      if (!mounted) return;

      if (_stories.length == 1) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _stories.removeAt(_currentIndex);
          if (_currentIndex >= _stories.length) {
            _currentIndex = _stories.length - 1;
          }
        });

        _loadStory();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _deleting = false);
      }
    }
  }

  @override
  void dispose() {
    _imageTimer?.cancel();

    _videoController?.removeListener(_videoListener);
    _videoController?.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_stories.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildMedia(),

            _buildTapAreas(),

            _buildTopControls(),

            if (_currentStory.caption.isNotEmpty)
              Positioned(
                left: 20,
                right: 20,
                bottom: 65,
                child: Text(
                  _currentStory.caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    shadows: [Shadow(color: Colors.black, blurRadius: 8)],
                  ),
                ),
              ),

            if (_isOwner)
              Positioned(
                left: 20,
                bottom: 18,
                child: Row(
                  children: [
                    const Icon(Icons.visibility_outlined, color: Colors.white),
                    const SizedBox(width: 7),
                    Text(
                      '$_viewCount views',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

            if (_deleting)
              Container(
                color: Colors.black54,
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedia() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_currentStory.isVideo) {
      final controller = _videoController;

      if (controller == null || !controller.value.isInitialized) {
        return const Center(
          child: Text(
            'Video unavailable',
            style: TextStyle(color: Colors.white),
          ),
        );
      }

      return Center(
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
      );
    }

    return Center(
      child: Image.network(
        _currentStory.signedUrl,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) {
          return const Center(
            child: Text(
              'Unable to display image',
              style: TextStyle(color: Colors.white),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTapAreas() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _previousStory,
            onLongPress: _togglePause,
            onLongPressUp: _togglePause,
            child: const SizedBox.expand(),
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _nextStory,
            onLongPress: _togglePause,
            onLongPressUp: _togglePause,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }

  Widget _buildTopControls() {
    return Positioned(
      top: 10,
      left: 12,
      right: 12,
      child: Column(
        children: [
          Row(
            children: List.generate(_stories.length, (index) {
              double progress = 0;

              if (index < _currentIndex) {
                progress = 1;
              } else if (index == _currentIndex) {
                if (_currentStory.isVideo &&
                    _videoController != null &&
                    _videoController!.value.isInitialized) {
                  final duration =
                      _videoController!.value.duration.inMilliseconds;
                  final position =
                      _videoController!.value.position.inMilliseconds;

                  if (duration > 0) {
                    progress = (position / duration).clamp(0.0, 1.0);
                  }
                } else if (_paused) {
                  progress = 0;
                }
              }

              return Expanded(
                child: Container(
                  height: 3,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: Colors.white30,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const CircleAvatar(
                radius: 19,
                backgroundColor: Colors.white24,
                child: Icon(Icons.person, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.storyGroup.userName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: _isOwner ? _deleteStory : _togglePause,
                icon: Icon(
                  _isOwner
                      ? Icons.delete_outline
                      : (_paused ? Icons.play_arrow : Icons.pause),
                  color: Colors.white,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
