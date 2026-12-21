import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../../profile/services/user_profile_service.dart';
import '../models/story_model.dart';

class StoryService {
  StoryService._();

  static final StoryService instance = StoryService._();

  static const String _storiesTable = 'stories';
  static const String _viewsTable = 'story_views';
  static const String _followsTable = 'follows';
  static const String _bucket = 'story-media';

  SupabaseClient get _db => SupabaseService.client;

  Future<StoryModel> uploadStory({
    required String evgId,
    required XFile file,
    required String mediaType,
    String caption = '',
  }) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final authenticatedEvgId = UserProfileService.evgIdFor(user.id);

    if (evgId != authenticatedEvgId) {
      throw Exception('You can only upload stories to your own account.');
    }

    if (mediaType != 'image' && mediaType != 'video') {
      throw Exception('Unsupported story media type.');
    }

    final extension = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : (mediaType == 'video' ? 'mp4' : 'jpg');

    final allowedExtensions = mediaType == 'video'
        ? ['mp4', 'mov']
        : ['jpg', 'jpeg', 'png', 'webp'];

    if (!allowedExtensions.contains(extension)) {
      throw Exception('This file format is not supported.');
    }

    final fileName =
        'story_${DateTime.now().microsecondsSinceEpoch}.$extension';

    final storagePath = '$evgId/$fileName';

    final contentType = _contentType(extension);

    try {
      final bytes = await file.readAsBytes();

      await SupabaseService.guard(
        () => _db.storage
            .from(_bucket)
            .uploadBinary(
              storagePath,
              bytes,
              fileOptions: FileOptions(contentType: contentType, upsert: false),
            ),
      );

      final result = await SupabaseService.guard(
        () => _db
            .from(_storiesTable)
            .insert({
              'user_id': evgId,
              'media_url': storagePath,
              'media_type': mediaType,
              'caption': caption.trim(),
            })
            .select()
            .single(),
      );

      return StoryModel.fromMap(Map<String, dynamic>.from(result));
    } catch (_) {
      try {
        await _db.storage.from(_bucket).remove([storagePath]);
      } catch (_) {}

      rethrow;
    }
  }

  String _contentType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'mov':
        return 'video/quicktime';
      case 'mp4':
      default:
        return 'video/mp4';
    }
  }

  Future<List<StoryGroup>> getActiveStoryGroups({
    required String currentEvgId,
  }) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final authenticatedEvgId = UserProfileService.evgIdFor(user.id);

    if (currentEvgId != authenticatedEvgId) {
      throw Exception('Invalid signed-in user.');
    }

    // Only include the current user and accounts they follow.
    final followRows = await SupabaseService.guard(
      () => _db
          .from(_followsTable)
          .select('following_id')
          .eq('follower_id', currentEvgId),
    );

    final allowedUserIds = <String>{
      currentEvgId,
      ...List<Map<String, dynamic>>.from(followRows)
          .map((row) => row['following_id'].toString()),
    };

    final rows = await SupabaseService.guard(
      () => _db
          .from(_storiesTable)
          .select()
          .inFilter('user_id', allowedUserIds.toList())
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .order('created_at', ascending: true),
    );

    final storyRows = List<Map<String, dynamic>>.from(rows);

    if (storyRows.isEmpty) return [];

    final userIds = storyRows.map((row) => row['user_id'].toString()).toSet();

    await UserProfileService.instance.loadProfiles(userIds);

    final grouped = <String, List<StoryModel>>{};

    for (final row in storyRows) {
      final userId = row['user_id'].toString();

      final profile = await UserProfileService.instance.getProfileByEvgId(
        userId,
      );

      final mediaPath = row['media_url'].toString();
      final signedUrl = await _createSignedUrl(mediaPath);

      final story = StoryModel.fromMap(
        row,
        userName: profile?.name ?? 'Event.Go member',
        username: profile?.username ?? '',
        profileImagePath: profile?.imagePath ?? '',
        signedUrl: signedUrl,
      );

      grouped.putIfAbsent(userId, () => []).add(story);
    }

    final groups = grouped.entries.map((entry) {
      final stories = entry.value;

      return StoryGroup(
        userId: entry.key,
        userName: stories.first.userName,
        username: stories.first.username,
        profileImagePath: stories.first.profileImagePath,
        stories: stories,
      );
    }).toList();

    groups.sort((a, b) {
      if (a.userId == currentEvgId) return -1;
      if (b.userId == currentEvgId) return 1;

      return b.stories.last.createdAt.compareTo(a.stories.last.createdAt);
    });

    return groups;
  }

  Future<String> _createSignedUrl(String path) async {
    return SupabaseService.guard(
      () => _db.storage.from(_bucket).createSignedUrl(path, 3600),
    );
  }

  Future<void> recordStoryView({
    required String storyId,
    required String viewerEvgId,
  }) async {
    final user = _db.auth.currentUser;

    if (user == null || viewerEvgId != UserProfileService.evgIdFor(user.id)) {
      throw Exception('Invalid story viewer.');
    }

    final existing = await SupabaseService.guard(
      () => _db
          .from(_viewsTable)
          .select('id')
          .eq('story_id', storyId)
          .eq('viewer_id', viewerEvgId)
          .maybeSingle(),
    );

    if (existing != null) return;

    await SupabaseService.guard(
      () => _db.from(_viewsTable).insert({
        'story_id': storyId,
        'viewer_id': viewerEvgId,
      }),
    );
  }

  Future<int> getStoryViewCount(String storyId) async {
    final rows = await SupabaseService.guard(
      () => _db.from(_viewsTable).select('id').eq('story_id', storyId),
    );

    return (rows as List).length;
  }

  Future<void> deleteStory(String storyId) async {
    final row = await SupabaseService.guard(
      () => _db
          .from(_storiesTable)
          .select('media_url')
          .eq('id', storyId)
          .maybeSingle(),
    );

    if (row == null) {
      throw Exception('Story not found.');
    }

    final mediaPath = row['media_url'].toString();

    await SupabaseService.guard(
      () => _db.from(_storiesTable).delete().eq('id', storyId),
    );

    await SupabaseService.guard(
      () => _db.storage.from(_bucket).remove([mediaPath]),
    );
  }
}
