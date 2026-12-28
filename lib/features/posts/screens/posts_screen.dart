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
  List<Map<String, dynamic>> _posts = [];

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    try {
      final rows = await _db.from('posts').select().order('created_at', ascending: false).limit(100);
      final posts = List<Map<String, dynamic>>.from(rows);
      for (final post in posts) {
        final path = post['media_path']?.toString() ?? '';
        if (path.isNotEmpty) {
          try {
            post['media_url'] = await _db.storage.from('post-media').createSignedUrl(path, 3600);
          } catch (_) {}
        }
        final likes = await _db.from('post_likes').select('user_id').eq('post_id', post['id']);
        post['like_count'] = likes.length;
        post['liked'] = likes.any((x) => x['user_id'] == widget.currentEvgId);
      }
      if (mounted) setState(() { _posts = posts; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      debugPrint('POST LOAD ERROR: $e');
    }
  }

  Future<void> _createPost() async {
    final picker = ImagePicker();
    final media = await picker.pickMedia(imageQuality: 85);
    if (media == null || !mounted) return;
    final caption = TextEditingController();
    final public = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create post'),
        content: TextField(
          controller: caption,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Write a caption...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Publish')),
        ],
      ),
    );
    if (public != true) { caption.dispose(); return; }
    setState(() => _loading = true);
    try {
      final ext = media.name.contains('.') ? media.name.split('.').last.toLowerCase() : 'jpg';
      final path = '${widget.currentEvgId}/${DateTime.now().microsecondsSinceEpoch}.$ext';
      await _db.storage.from('post-media').upload(path, File(media.path));
      await _db.from('posts').insert({
        'user_id': widget.currentEvgId,
        'caption': caption.text.trim(),
        'media_path': path,
        'visibility': 'public',
      });
      caption.dispose();
      await _loadPosts();
      if (mounted) _message('Post published.');
    } catch (e) {
      caption.dispose();
      if (mounted) { setState(() => _loading = false); _message('Could not publish post: $e'); }
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    try {
      final query = _db.from('post_likes').delete().eq('post_id', post['id']).eq('user_id', widget.currentEvgId);
      if (post['liked'] == true) {
        await query;
      } else {
        await _db.from('post_likes').insert({'post_id': post['id'], 'user_id': widget.currentEvgId});
      }
      await _loadPosts();
    } catch (e) { _message('Unable to update like: $e'); }
  }

  Future<void> _share(Map<String, dynamic> post) async {
    final caption = (post['caption'] ?? '').toString();
    final text = 'Event.Go post by ${post['user_id']}\n${caption.isEmpty ? 'Check out this post on Event.Go.' : caption}\nPost ID: ${post['id']}';
    await SharePlus.instance.share(ShareParams(text: text, subject: 'Event.Go post'));
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Posts'), actions: [
        IconButton(onPressed: _createPost, icon: const Icon(Icons.add_a_photo_outlined), tooltip: 'Create post'),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createPost,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create post'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPosts,
              child: _posts.isEmpty
                  ? ListView(children: const [
                      SizedBox(height: 150),
                      Icon(Icons.photo_library_outlined, size: 55, color: Colors.grey),
                      SizedBox(height: 12),
                      Center(child: Text('No posts yet. Share your first moment!')),
                    ])
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                      itemCount: _posts.length,
                      itemBuilder: (context, index) {
                        final post = _posts[index];
                        final url = post['media_url']?.toString() ?? '';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 18),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.outlineVariant
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            ListTile(
                              leading: CircleAvatar(backgroundColor: AppColors.primary.withValues(alpha: .12), child: const Icon(Icons.person, color: AppColors.primary)),
                              title: Text(post['user_id']?.toString() ?? 'Event.Go user', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: const Text('Event.Go post'),
                            ),
                            if (url.isNotEmpty)
                              Image.network(url, width: double.infinity, height: 280, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox(height: 120, child: Center(child: Icon(Icons.broken_image_outlined)))),
                            if ((post['caption'] ?? '').toString().isNotEmpty)
                              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(post['caption'].toString())),
                            OverflowBar(alignment: MainAxisAlignment.start, children: [
                              TextButton.icon(onPressed: () => _toggleLike(post), icon: Icon(post['liked'] == true ? Icons.favorite : Icons.favorite_border, color: post['liked'] == true ? Colors.red : null), label: Text('${post['like_count'] ?? 0}')),
                              TextButton.icon(onPressed: () => _share(post), icon: const Icon(Icons.share_outlined), label: const Text('Share')),
                            ]),
                          ]),
                        );
                      },
                    ),
            ),
    );
  }
}
