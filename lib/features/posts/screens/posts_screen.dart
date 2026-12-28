import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_colors.dart';

class PostsScreen extends StatefulWidget {
  final String currentEvgId;
  const PostsScreen({super.key, required this.currentEvgId});

  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  bool _publishing = false;
  final Set<String> _liking = <String>{};
  List<Map<String, dynamic>> _posts = [];

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    if (_posts.isEmpty && mounted) setState(() => _loading = true);
    try {
      final rows = await _db.from('posts').select()
          .order('created_at', ascending: false).limit(100);
      final posts = List<Map<String, dynamic>>.from(rows);
      final ids = posts.map((p) => p['id']).whereType<Object>().toList();

      if (ids.isNotEmpty) {
        final likes = await _db.from('post_likes').select('post_id,user_id')
            .inFilter('post_id', ids);
        final counts = <String, int>{};
        final mine = <String>{};
        for (final like in likes) {
          final id = like['post_id'].toString();
          counts[id] = (counts[id] ?? 0) + 1;
          if (like['user_id']?.toString() == widget.currentEvgId) mine.add(id);
        }
        await Future.wait(posts.map((post) async {
          final id = post['id'].toString();
          post['like_count'] = counts[id] ?? 0;
          post['liked'] = mine.contains(id);
          final mediaPath = post['media_path']?.toString() ?? '';
          if (mediaPath.isNotEmpty) {
            try {
              post['media_url'] = await _db.storage.from('post-media')
                  .createSignedUrl(mediaPath, 3600);
            } catch (error) {
              debugPrint('POST IMAGE URL ERROR: $error');
            }
          }
        }));
      }
      if (mounted) setState(() { _posts = posts; _loading = false; });
    } catch (error) {
      debugPrint('POST LOAD ERROR: $error');
      if (mounted) {
        setState(() => _loading = false);
        _message('Could not load posts. Pull down to try again.');
      }
    }
  }

  Future<void> _createPost() async {
    if (_publishing) return;
    TextEditingController? caption;
    try {
      final media = await ImagePicker().pickMedia(imageQuality: 85);
      if (media == null || !mounted) return;
      caption = TextEditingController();
      final publish = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Create a post'),
          content: TextField(
            controller: caption,
            maxLines: 4,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'What would you like to share?',
              alignLabelWithHint: true,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.publish_rounded),
              label: const Text('Publish'),
            ),
          ],
        ),
      );
      if (publish != true) return;
      setState(() => _publishing = true);
      final extension = media.name.contains('.')
          ? media.name.split('.').last.toLowerCase() : 'jpg';
      final safeExtension =
          RegExp(r'^[a-z0-9]{1,8}$').hasMatch(extension) ? extension : 'jpg';
      final path =
          '${widget.currentEvgId}/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
      await _db.storage.from('post-media').upload(path, File(media.path));
      await _db.from('posts').insert({
        'user_id': widget.currentEvgId,
        'caption': caption.text.trim(),
        'media_path': path,
        'visibility': 'public',
      });
      await _loadPosts();
      if (mounted) _message('Your post is live.');
    } catch (error) {
      debugPrint('POST CREATE ERROR: $error');
      if (mounted) _message('Could not publish post. Please try again.');
    } finally {
      caption?.dispose();
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    final id = post['id'].toString();
    if (!_liking.add(id)) return;
    final wasLiked = post['liked'] == true;
    setState(() {
      post['liked'] = !wasLiked;
      post['like_count'] = ((post['like_count'] as int?) ?? 0) +
          (wasLiked ? -1 : 1);
    });
    try {
      if (wasLiked) {
        await _db.from('post_likes').delete()
            .eq('post_id', post['id']).eq('user_id', widget.currentEvgId);
      } else {
        await _db.from('post_likes').insert({
          'post_id': post['id'], 'user_id': widget.currentEvgId,
        });
      }
    } catch (error) {
      debugPrint('POST LIKE ERROR: $error');
      if (mounted) {
        setState(() {
          post['liked'] = wasLiked;
          post['like_count'] = ((post['like_count'] as int?) ?? 0) +
              (wasLiked ? 1 : -1);
        });
        _message('Could not update your like.');
      }
    } finally {
      _liking.remove(id);
    }
  }

  Future<void> _share(Map<String, dynamic> post) async {
    final caption = (post['caption'] ?? '').toString().trim();
    final text = [
      'Event.Go post by ${post['user_id']}',
      if (caption.isNotEmpty) caption,
      'Post ID: ${post['id']}',
      'Discover and share experiences with Event.Go.',
    ].join('\n\n');
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Event.Go post'),
      );
    } catch (error) {
      debugPrint('POST SHARE ERROR: $error');
      if (mounted) _message('Unable to open the share menu.');
    }
  }

  String _timeLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'Recently';
    final difference = DateTime.now().difference(date.toLocal());
    if (difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value), behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community posts'),
        actions: [
          IconButton(
            tooltip: 'Refresh posts',
            onPressed: _loadPosts,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _publishing ? null : _createPost,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: _publishing
            ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.add_rounded),
        label: Text(_publishing ? 'Publishing...' : 'Create post'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPosts,
              child: _posts.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 110),
                        Icon(Icons.photo_library_outlined, size: 62,
                            color: theme.colorScheme.primary.withValues(alpha: .65)),
                        const SizedBox(height: 16),
                        Text('Your feed starts here',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text(
                          'Share a moment, an event, or something worth remembering.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        Center(child: FilledButton.icon(
                          onPressed: _createPost,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Create your first post'),
                        )),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 100),
                      itemCount: _posts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) =>
                          _buildPostCard(context, _posts[index]),
                    ),
            ),
    );
  }

  Widget _buildPostCard(BuildContext context, Map<String, dynamic> post) {
    final theme = Theme.of(context);
    final url = post['media_url']?.toString() ?? '';
    final liked = post['liked'] == true;
    final userId = post['user_id']?.toString() ?? 'Event.Go user';
    final caption = post['caption']?.toString() ?? '';
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: .13),
                child: const Icon(Icons.person_rounded,
                    color: AppColors.primary),
              ),
              const SizedBox(width: 11),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(userId, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800)),
                  Text(_timeLabel(post['created_at']),
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              )),
              Icon(Icons.public_rounded, size: 19,
                  color: theme.colorScheme.onSurfaceVariant),
            ]),
          ),
          if (url.isNotEmpty)
            AspectRatio(
              aspectRatio: 1,
              child: Image.network(
                url, width: double.infinity, fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child
                    : const Center(child: CircularProgressIndicator()),
                errorBuilder: (context, error, stackTrace) => Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: const Center(
                      child: Icon(Icons.broken_image_outlined, size: 42)),
                ),
              ),
            ),
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(caption,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 3, 8, 7),
            child: Row(children: [
              TextButton.icon(
                onPressed: _liking.contains(post['id'].toString())
                    ? null : () => _toggleLike(post),
                icon: Icon(
                  liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: liked ? AppColors.primary : null,
                ),
                label: Text('${post['like_count'] ?? 0}'),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _share(post),
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text('Share'),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
