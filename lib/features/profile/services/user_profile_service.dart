import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';

class UserProfileInfo {
  final String name;
  final String username;
  final String imagePath;
  final String email;
  final String phone;
  final String evgId;
  final String publicEvgId;
  final bool isPrivate;

  const UserProfileInfo({
    required this.name,
    this.username = '',
    this.imagePath = '',
    this.email = '',
    this.phone = '',
    this.evgId = '',
    this.publicEvgId = '',
    this.isPrivate = false,
  });

  Map<String, dynamic> toMap() => {
    'name': name,
    'username': username,
    'image_path': imagePath,
    'email': email,
    'phone': phone,
    'user_id': evgId,
    'evg_id': publicEvgId,
    'is_private': isPrivate,
  };

  factory UserProfileInfo.fromMap(Map<String, dynamic> data) => UserProfileInfo(
    name: data['name'] as String? ?? '',
    username: data['username'] as String? ?? '',
    email: data['email'] as String? ?? '',
    phone: data['phone'] as String? ?? '',
    evgId: data['user_id'] as String? ?? data['evgId'] as String? ?? '',
    publicEvgId: data['evg_id'] as String? ?? data['publicEvgId'] as String? ?? '',
    imagePath:
        data['image_path'] as String? ?? data['imagePath'] as String? ?? '',
    isPrivate:
        data['is_private'] as bool? ?? data['isPrivate'] as bool? ?? false,
  );
}

class UserProfileService {
  UserProfileService._internal();

  static final UserProfileService instance = UserProfileService._internal();

  static const _table = 'profiles';
  static const _requestsTable = 'follow_requests';
  static const _followsTable = 'follows';

  SupabaseClient get _db => SupabaseService.client;

  final Map<String, UserProfileInfo> _profiles = {};

  static String evgIdFor(String userId) => 'EVG-${userId.toUpperCase()}';

  UserProfileInfo? getProfile(String userId) => _profiles[userId];

  void clearCache() => _profiles.clear();

  // --------------------------------------------------
  // EVG ID
  // --------------------------------------------------

  Future<String> getEvgId(String userId) async {
    var profile = await _load(userId);

    if (profile == null) {
      final user = _db.auth.currentUser;

      if (user == null || user.id != userId) {
        throw Exception('Please sign in again.');
      }

      profile = await createOrGetProfile(
        firebaseUid: userId,
        name:
            user.userMetadata?['name'] as String? ??
            user.email?.split('@').first ??
            'Event.Go member',
        username: user.userMetadata?['username'] as String? ?? '',
        email: user.email ?? '',
        phone: user.userMetadata?['phone'] as String? ?? user.phone ?? '',
      );
    }

    return profile.evgId;
  }

  // --------------------------------------------------
  // CREATE OR GET PROFILE
  // --------------------------------------------------

  Future<UserProfileInfo> createOrGetProfile({
    required String firebaseUid,
    required String name,
    required String email,
    required String phone,
    String username = '',
  }) async {
    final existing = await _load(firebaseUid);

    if (existing != null) {
      return existing;
    }

    final id = evgIdFor(firebaseUid);
    final normalizedUsername = username.trim().toLowerCase();

    await SupabaseService.guard(
      () => _db
          .from(_table)
          .upsert(
            {
              'user_id': id,
              'name': name,
              'username': normalizedUsername.isEmpty
                  ? null
                  : normalizedUsername,
              'email': email,
              'phone': phone,
            },
            onConflict: 'user_id',
            ignoreDuplicates: true,
          ),
    );

    final savedRow = await SupabaseService.guard(
      () => _db.from(_table).select('evg_id').eq('user_id', id).maybeSingle(),
    );

    final profile = UserProfileInfo(
      name: name,
      username: normalizedUsername,
      email: email,
      phone: phone,
      evgId: id,
      publicEvgId: savedRow?['evg_id'] as String? ?? '',
    );

    _profiles[firebaseUid] = profile;
    _profiles[id] = profile;

    return profile;
  }

  // --------------------------------------------------
  // USERNAME VALIDATION
  // --------------------------------------------------

  bool isValidUsername(String username) {
    return RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(username.trim().toLowerCase());
  }

  Future<bool> isUsernameAvailable(String username) async {
    final normalized = username.trim().toLowerCase();

    if (!isValidUsername(normalized)) {
      return false;
    }

    final result = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select('user_id')
          .ilike('username', normalized)
          .limit(1),
    );

    return (result as List).isEmpty;
  }

  // --------------------------------------------------
  // UPDATE PROFILE
  // --------------------------------------------------

  Future<void> updateLocalProfile({
    required String firebaseUid,
    required String name,
    required String email,
    required String phone,
    String? username,
    String? imagePath,
  }) async {
    final id = evgIdFor(firebaseUid);
    final old = await _load(firebaseUid);

    final normalizedUsername =
        username?.trim().toLowerCase() ?? old?.username ?? '';

    if (username != null && normalizedUsername.isNotEmpty) {
      if (!isValidUsername(normalizedUsername)) {
        throw Exception('Invalid username.');
      }

      final available = await isUsernameAvailable(normalizedUsername);

      if (!available && normalizedUsername != old?.username) {
        throw Exception('Username is already taken.');
      }
    }

    final payload = <String, dynamic>{
      'name': name,
      'email': email,
      'phone': phone,
      'username': normalizedUsername.isEmpty ? null : normalizedUsername,
      if (imagePath != null) 'image_path': imagePath,
    };

    final rows = await SupabaseService.guard(
      () =>
          _db.from(_table).update(payload).eq('user_id', id).select('user_id'),
    );

    if (rows.isEmpty) {
      await SupabaseService.guard(
        () => _db.from(_table).insert({'user_id': id, ...payload}),
      );
    }

    final profile = UserProfileInfo(
      name: name,
      username: normalizedUsername,
      email: email,
      phone: phone,
      evgId: id,
      imagePath: imagePath ?? old?.imagePath ?? '',
      isPrivate: old?.isPrivate ?? false,
    );

    _profiles[firebaseUid] = profile;
    _profiles[id] = profile;
  }

  // --------------------------------------------------
  // LOAD PUBLIC PROFILES
  // --------------------------------------------------

  Future<void> loadProfiles(Iterable<String> evgIds) async {
    final missing = evgIds
        .where((id) => !_profiles.containsKey(id))
        .toSet()
        .toList();

    if (missing.isEmpty) return;

    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc('get_public_profiles', params: {'p_user_ids': missing}),
    );

    if (result is! List) return;

    for (final row in result) {
      final map = Map<String, dynamic>.from(row as Map);
      final id = map['user_id'] as String;

      final profile = UserProfileInfo(
        name: map['name'] as String? ?? '',
        username: map['username'] as String? ?? '',
        imagePath: map['image_path'] as String? ?? '',
        evgId: id,
        publicEvgId: map['evg_id'] as String? ?? '',
        isPrivate: map['is_private'] as bool? ?? false,
      );

      _profiles[id] = profile;
    }
  }

  Future<UserProfileInfo?> getProfileByEvgId(String evgId) async {
    return _load(evgId);
  }

  // --------------------------------------------------
  // PRIVACY
  // --------------------------------------------------

  Future<bool> isPrivateProfile(String evgId) async {
    final profile = await _load(evgId);
    return profile?.isPrivate ?? false;
  }

  Future<void> updatePrivacy(bool isPrivate) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final evgId = await getEvgId(user.id);

    await SupabaseService.guard(
      () => _db
          .from(_table)
          .update({'is_private': isPrivate})
          .eq('user_id', evgId),
    );

    final old = await _load(user.id);

    if (old != null) {
      final updated = UserProfileInfo(
        name: old.name,
        username: old.username,
        imagePath: old.imagePath,
        email: old.email,
        phone: old.phone,
        evgId: old.evgId,
        publicEvgId: old.publicEvgId,
        isPrivate: isPrivate,
      );

      _profiles[user.id] = updated;
      _profiles[evgId] = updated;
    }
  }

  // --------------------------------------------------
  // FOLLOW USER
  // --------------------------------------------------

  Future<void> followUser(String targetEvgId) async {
    try {
      final user = _db.auth.currentUser;

      if (user == null) {
        throw Exception('Please sign in again.');
      }

      final myEvgId = await getEvgId(user.id);

      if (myEvgId == targetEvgId) {
        throw Exception('You cannot follow yourself.');
      }

      final alreadyFollowing = await isFollowing(targetEvgId);

      if (alreadyFollowing) {
        throw Exception('You are already following this user.');
      }

      final targetProfile = await _load(targetEvgId);

      if (targetProfile == null) {
        throw Exception('This user profile could not be found.');
      }

      if (targetProfile.isPrivate) {
        await SupabaseService.guard(
          () => _db.from(_requestsTable).upsert({
            'follower_id': myEvgId,
            'following_id': targetEvgId,
            'status': 'pending',
          }, onConflict: 'follower_id,following_id'),
        );
      } else {
        await SupabaseService.guard(
          () => _db.from(_followsTable).insert({
            'follower_id': myEvgId,
            'following_id': targetEvgId,
          }),
        );
      }
    } catch (e, stackTrace) {
      print('FOLLOW USER ERROR: $e');
      print(stackTrace);
      rethrow;
    }
  }

  // --------------------------------------------------
  // UNFOLLOW USER
  // --------------------------------------------------

  Future<void> unfollowUser(String targetEvgId) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final myEvgId = await getEvgId(user.id);

    await SupabaseService.guard(
      () => _db
          .from(_followsTable)
          .delete()
          .eq('follower_id', myEvgId)
          .eq('following_id', targetEvgId),
    );
  }

  // --------------------------------------------------
  // CANCEL FOLLOW REQUEST
  // --------------------------------------------------

  Future<void> cancelFollowRequest(String targetEvgId) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final myEvgId = await getEvgId(user.id);

    await SupabaseService.guard(
      () => _db
          .from(_requestsTable)
          .delete()
          .eq('follower_id', myEvgId)
          .eq('following_id', targetEvgId)
          .eq('status', 'pending'),
    );
  }

  // --------------------------------------------------
  // ACCEPT OR REJECT FOLLOW REQUEST
  // --------------------------------------------------

  Future<void> respondToFollowRequest({
    required String followerEvgId,
    required bool accept,
  }) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final myEvgId = await getEvgId(user.id);

    await SupabaseService.guard(
      () => _db
          .from(_requestsTable)
          .update({'status': accept ? 'accepted' : 'rejected'})
          .eq('follower_id', followerEvgId)
          .eq('following_id', myEvgId)
          .eq('status', 'pending'),
    );

    if (accept) {
      final alreadyFollowing = await SupabaseService.guard(
        () => _db
            .from(_followsTable)
            .select('id')
            .eq('follower_id', followerEvgId)
            .eq('following_id', myEvgId)
            .maybeSingle(),
      );

      if (alreadyFollowing == null) {
        await SupabaseService.guard(
          () => _db.from(_followsTable).insert({
            'follower_id': followerEvgId,
            'following_id': myEvgId,
          }),
        );
      }
    }
  }

  // --------------------------------------------------
  // GET PENDING FOLLOW REQUESTS
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> getPendingFollowRequests() async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    final myEvgId = await getEvgId(user.id);

    final rows = await SupabaseService.guard(
      () => _db
          .from(_requestsTable)
          .select()
          .eq('following_id', myEvgId)
          .eq('status', 'pending')
          .order('created_at', ascending: false),
    );

    return List<Map<String, dynamic>>.from(rows);
  }

  // --------------------------------------------------
  // CHECK FOLLOWING
  // --------------------------------------------------

  Future<bool> isFollowing(String targetEvgId) async {
    final user = _db.auth.currentUser;

    if (user == null) return false;

    final myEvgId = await getEvgId(user.id);

    final row = await SupabaseService.guard(
      () => _db
          .from(_followsTable)
          .select('id')
          .eq('follower_id', myEvgId)
          .eq('following_id', targetEvgId)
          .maybeSingle(),
    );

    return row != null;
  }

  // --------------------------------------------------
  // FOLLOWERS COUNT
  // --------------------------------------------------

  Future<int> getFollowersCount(String evgId) async {
    final rows = await SupabaseService.guard(
      () => _db.from(_followsTable).select('id').eq('following_id', evgId),
    );

    return rows.length;
  }

  // --------------------------------------------------
  // FOLLOWING COUNT
  // --------------------------------------------------

  Future<int> getFollowingCount(String evgId) async {
    final rows = await SupabaseService.guard(
      () => _db.from(_followsTable).select('id').eq('follower_id', evgId),
    );

    return rows.length;
  }

  // --------------------------------------------------
  // GET FOLLOWERS PROFILES
  // --------------------------------------------------

  Future<List<UserProfileInfo>> getFollowers(String evgId) async {
    final rows = await SupabaseService.guard(
      () => _db
          .from(_followsTable)
          .select('follower_id')
          .eq('following_id', evgId)
          .order('created_at', ascending: false),
    );

    final ids = rows
        .map((row) => row['follower_id'] as String)
        .toSet()
        .toList();

    await loadProfiles(ids);

    return ids.map((id) => _profiles[id]).whereType<UserProfileInfo>().toList();
  }

  // --------------------------------------------------
  // GET FOLLOWING PROFILES
  // --------------------------------------------------

  Future<List<UserProfileInfo>> getFollowing(String evgId) async {
    final rows = await SupabaseService.guard(
      () => _db
          .from(_followsTable)
          .select('following_id')
          .eq('follower_id', evgId)
          .order('created_at', ascending: false),
    );

    final ids = rows
        .map((row) => row['following_id'] as String)
        .toSet()
        .toList();

    await loadProfiles(ids);

    return ids.map((id) => _profiles[id]).whereType<UserProfileInfo>().toList();
  }

  // --------------------------------------------------
  // LOAD ONE PROFILE
  // --------------------------------------------------

  Future<UserProfileInfo?> _load(String userId) async {
    if (_profiles.containsKey(userId)) {
      return _profiles[userId];
    }

    final id = userId.startsWith('EVG-') ? userId : evgIdFor(userId);

    final row = await SupabaseService.guard(
      () => _db.from(_table).select().eq('user_id', id).maybeSingle(),
    );

    if (row == null) return null;

    final profile = UserProfileInfo(
      name: row['name'] as String? ?? '',
      username: row['username'] as String? ?? '',
      email: row['email'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      imagePath: row['image_path'] as String? ?? '',
      evgId: row['user_id'] as String,
      publicEvgId: row['evg_id'] as String? ?? '',
      isPrivate: row['is_private'] as bool? ?? false,
    );

    _profiles[userId] = profile;
    _profiles[id] = profile;

    return profile;
  }
}
