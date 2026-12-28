import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../../profile/services/user_profile_service.dart';
import '../models/community_model.dart';

class CommunityService {
  CommunityService._internal();

  static final CommunityService instance = CommunityService._internal();

  static const _table = 'communities';
  static const _members = 'community_members';
  static const _requests = 'community_join_requests';
  static const _roles = 'community_member_roles';
  static const _invitations = 'community_invitations';
  static const _imageBucket = 'event-images';

  static const _withMembers = '*, community_members(user_id)';

  SupabaseClient get _db => SupabaseService.client;

  String _generateCommunityId() =>
      'COM-${DateTime.now().microsecondsSinceEpoch}';

  String get _currentEvgId {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    return UserProfileService.evgIdFor(user.id);
  }

  bool _isCurrentUser(String userId) {
    final user = _db.auth.currentUser;
    if (user == null) return false;

    return UserProfileService.evgIdFor(user.id) == userId;
  }

  // ============================================================
  // COMMUNITY COVER IMAGE
  // ============================================================

  Future<String> _uploadCommunityCover({
    required XFile image,
    required String communityId,
  }) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final file = File(image.path);

    if (!await file.exists()) {
      throw Exception('Selected image could not be found.');
    }

    final size = await file.length();

    if (size > 5 * 1024 * 1024) {
      throw Exception('Image must be smaller than 5 MB.');
    }

    final extension = image.path.split('.').last.toLowerCase();

    const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

    if (!allowedExtensions.contains(extension)) {
      throw Exception('Please select a JPG, PNG or WebP image.');
    }

    final evgId = UserProfileService.evgIdFor(user.id);

    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$extension';

    final filePath = '$evgId/communities/$communityId/$fileName';

    final contentType = extension == 'png'
        ? 'image/png'
        : extension == 'webp'
        ? 'image/webp'
        : 'image/jpeg';

    await _db.storage
        .from(_imageBucket)
        .upload(
          filePath,
          file,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    return _db.storage.from(_imageBucket).getPublicUrl(filePath);
  }

  // ============================================================
  // CREATE COMMUNITY
  // ============================================================

  Future<CommunityModel> createCommunity({
    required String creatorUserId,
    required String name,
    required String description,
    required String category,
    bool isPublic = true,
    XFile? coverImage,
  }) async {
    if (!_isCurrentUser(creatorUserId)) {
      throw Exception('Please sign in again.');
    }

    if (name.trim().isEmpty) {
      throw ArgumentError('Community name is required.');
    }

    final communityId = _generateCommunityId();

    String coverImageUrl = '';

    if (coverImage != null) {
      coverImageUrl = await _uploadCommunityCover(
        image: coverImage,
        communityId: communityId,
      );
    }

    final community = CommunityModel(
      communityId: communityId,
      creatorUserId: creatorUserId,
      name: name.trim(),
      description: description.trim(),
      category: category.trim(),
      createdAt: DateTime.now(),
      memberIds: [creatorUserId],
      isPublic: isPublic,
      coverImageUrl: coverImageUrl,
    );

    final row = RowMapper.toRow(community.toMap())..remove('member_ids');

    await SupabaseService.guard(() => _db.from(_table).insert(row));

    return community;
  }

  // ============================================================
  // GET COMMUNITIES
  // ============================================================

  Future<List<CommunityModel>> getAllCommunities() {
    return _list(
      _db
          .from(_table)
          .select(_withMembers)
          .order('created_at', ascending: false),
    );
  }

  Future<CommunityModel?> getCommunityById(String communityId) async {
    final row = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select(_withMembers)
          .eq('community_id', communityId)
          .maybeSingle(),
    );

    return row == null ? null : _fromRow(row);
  }

  Future<List<CommunityModel>> getCommunitiesByIds(
    List<String> communityIds,
  ) {
    final ids = communityIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (ids.isEmpty) return Future.value([]);

    return _list(
      _db
          .from(_table)
          .select(_withMembers)
          .inFilter('community_id', ids)
          .order('created_at', ascending: false),
    );
  }

  Future<List<CommunityModel>> getCommunitiesByCreator(String userId) {
    return _list(
      _db
          .from(_table)
          .select(_withMembers)
          .eq('creator_user_id', userId)
          .order('created_at', ascending: false),
    );
  }

  Future<List<CommunityModel>> getCommunitiesByMember(String userId) async {
    final memberships = await SupabaseService.guard(
      () => _db.from(_members).select('community_id').eq('user_id', userId),
    );

    final ids = memberships
        .map((row) => row['community_id'] as String)
        .toList();

    if (ids.isEmpty) return [];

    return _list(
      _db
          .from(_table)
          .select(_withMembers)
          .inFilter('community_id', ids)
          .order('created_at', ascending: false),
    );
  }

  // ============================================================
  // UPDATE COMMUNITY
  // ============================================================

  Future<bool> updateCommunity({
    required String communityId,
    required String creatorUserId,
    required CommunityModel updatedCommunity,
    XFile? coverImage,
  }) async {
    if (!_isCurrentUser(creatorUserId)) return false;

    if (updatedCommunity.communityId != communityId ||
        updatedCommunity.creatorUserId != creatorUserId ||
        updatedCommunity.name.trim().isEmpty) {
      return false;
    }

    String? newCoverImageUrl;

    if (coverImage != null) {
      newCoverImageUrl = await _uploadCommunityCover(
        image: coverImage,
        communityId: communityId,
      );
    }

    final updateData = <String, dynamic>{
      'name': updatedCommunity.name.trim(),
      'description': updatedCommunity.description.trim(),
      'category': updatedCommunity.category.trim(),
      'is_public': updatedCommunity.isPublic,
    };

    if (newCoverImageUrl != null) {
      updateData['cover_image_url'] = newCoverImageUrl;
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .update(updateData)
          .eq('community_id', communityId)
          .eq('creator_user_id', creatorUserId)
          .select('community_id'),
    );

    return rows.isNotEmpty;
  }

  // ============================================================
  // JOIN PUBLIC COMMUNITY
  // ============================================================

  Future<bool> joinCommunity({
    required String communityId,
    required String userId,
  }) async {
    if (!_isCurrentUser(userId)) return false;

    final community = await getCommunityById(communityId);

    if (community == null || !community.isPublic) {
      return false;
    }

    try {
      await SupabaseService.guard(
        () => _db.from(_members).insert({
          'community_id': communityId,
          'user_id': userId,
        }),
      );

      return true;
    } on PostgrestException catch (e) {
      if (e.code == '23505' || e.code == '23503' || e.code == '42501') {
        return false;
      }

      throw Exception(e.message);
    }
  }

  // ============================================================
  // PRIVATE COMMUNITY JOIN REQUEST
  // ============================================================

  Future<bool> requestToJoinCommunity({
    required String communityId,
    required String userId,
  }) async {
    if (!_isCurrentUser(userId)) return false;

    final community = await getCommunityById(communityId);

    if (community == null || community.isPublic) {
      return false;
    }

    if (community.memberIds.contains(userId)) {
      return false;
    }

    try {
      await SupabaseService.guard(
        () => _db.from(_requests).upsert({
          'community_id': communityId,
          'user_id': userId,
          'status': 'pending',
        }, onConflict: 'community_id,user_id'),
      );

      return true;
    } on PostgrestException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<List<Map<String, dynamic>>> getJoinRequests(String communityId) async {
    final creatorId = _currentEvgId;

    final community = await getCommunityById(communityId);

    if (community == null || community.creatorUserId != creatorId) {
      throw Exception('Only the community creator can view requests.');
    }

    return SupabaseService.guard(
      () => _db
          .from(_requests)
          .select('id, community_id, user_id, status, created_at')
          .eq('community_id', communityId)
          .eq('status', 'pending')
          .order('created_at', ascending: false),
    );
  }

  Future<void> respondToJoinRequest({
    required int requestId,
    required String status,
  }) async {
    if (status != 'accepted' && status != 'rejected') {
      throw ArgumentError('Invalid request status.');
    }

    if (_db.auth.currentUser == null) {
      throw Exception('Please sign in again.');
    }

    await SupabaseService.guard(
      () => _db.rpc(
        'respond_community_join_request',
        params: {'p_request_id': requestId, 'p_status': status},
      ),
    );
  }

  /// Loads join-request statuses for several communities in one query.
  /// This avoids an N+1 request pattern on the community discovery screen.
  Future<Map<String, String>> getMyJoinRequestStatuses({
    required List<String> communityIds,
    required String userId,
  }) async {
    if (!_isCurrentUser(userId) || communityIds.isEmpty) return {};

    final rows = await SupabaseService.guard(
      () => _db
          .from(_requests)
          .select('community_id, status')
          .eq('user_id', userId)
          .inFilter('community_id', communityIds),
    );

    return {
      for (final row in rows)
        row['community_id'] as String: row['status'] as String,
    };
  }

  Future<String?> getMyJoinRequestStatus({
    required String communityId,
    required String userId,
  }) async {
    if (!_isCurrentUser(userId)) return null;

    final row = await SupabaseService.guard(
      () => _db
          .from(_requests)
          .select('status')
          .eq('community_id', communityId)
          .eq('user_id', userId)
          .maybeSingle(),
    );

    return row?['status'] as String?;
  }

  // ============================================================
  // SEARCH USER BY EVENT.GO ID
  // ============================================================

  Future<Map<String, dynamic>?> searchUserByEvgId(String evgId) async {
    final normalizedId = evgId.trim().toUpperCase();

    if (!RegExp(
      r'^EVG-[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$',
    ).hasMatch(normalizedId)) {
      throw ArgumentError('Enter a valid Event.Go ID.');
    }

    if (normalizedId == _currentEvgId) {
      throw Exception('You cannot invite yourself.');
    }

    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc(
        'get_public_profiles',
        params: {'p_user_ids': [normalizedId]},
      ),
    );

    if (result is! List || result.isEmpty) return null;
    return Map<String, dynamic>.from(result.first as Map);
  }

  // ============================================================
  // SEND COMMUNITY INVITATION
  // ============================================================

  Future<String> sendCommunityInvitation({
    required String communityId,
    required String invitedUserId,
    String assignedRole = 'member',
  }) async {
    const allowedRoles = ['admin', 'sub_admin', 'moderator', 'member'];

    if (!allowedRoles.contains(assignedRole)) {
      throw ArgumentError('Invalid invitation role.');
    }

    final result = await SupabaseService.guard(
      () => _db.rpc(
        'send_community_invitation',
        params: {
          'p_community_id': communityId,
          'p_invited_user_id': invitedUserId,
          'p_assigned_role': assignedRole,
        },
      ),
    );

    if (result == null) {
      throw Exception('Invitation could not be created.');
    }

    return result.toString();
  }

  // ============================================================
  // GET MY PENDING COMMUNITY INVITATIONS
  // ============================================================

  Future<List<Map<String, dynamic>>> getMyPendingCommunityInvitations() async {
    final userId = _currentEvgId;

    final rows = await SupabaseService.guard(
      () => _db
          .from(_invitations)
          .select()
          .eq('invited_user_id', userId)
          .eq('status', 'pending')
          .order('created_at', ascending: false),
    );

    if (rows.isEmpty) return [];

    final communityIds = rows
        .map((row) => row['community_id'] as String)
        .toSet()
        .toList();

    final inviterIds = rows
        .map((row) => row['invited_by'] as String)
        .toSet()
        .toList();

    final communities = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select('community_id, name, cover_image_url')
          .inFilter('community_id', communityIds),
    );

    final profiles = await _getProfilesByIds(inviterIds);

    final communityMap = {
      for (final community in communities)
        community['community_id'] as String: community,
    };

    final profileMap = {
      for (final profile in profiles) profile['user_id'] as String: profile,
    };

    return rows.map((row) {
      final invitation = Map<String, dynamic>.from(row);

      invitation['community'] = communityMap[row['community_id']];

      invitation['inviter'] = profileMap[row['invited_by']];

      return invitation;
    }).toList();
  }

  // ============================================================
  // GET INVITATIONS SENT FOR A COMMUNITY
  // ============================================================

  Future<List<Map<String, dynamic>>> getCommunityInvitations(
    String communityId,
  ) async {
    final rows = await SupabaseService.guard(
      () => _db
          .from(_invitations)
          .select()
          .eq('community_id', communityId)
          .order('created_at', ascending: false),
    );

    if (rows.isEmpty) return [];

    final userIds = rows
        .map((row) => row['invited_user_id'] as String)
        .toSet()
        .toList();

    final profiles = await _getProfilesByIds(userIds);

    final profileMap = {
      for (final profile in profiles) profile['user_id'] as String: profile,
    };

    return rows.map((row) {
      final invitation = Map<String, dynamic>.from(row);

      invitation['invited_profile'] = profileMap[row['invited_user_id']];

      return invitation;
    }).toList();
  }

  // ============================================================
  // ACCEPT INVITATION
  // ============================================================

  Future<bool> acceptCommunityInvitation(String invitationId) async {
    final result = await SupabaseService.guard(
      () => _db.rpc(
        'accept_community_invitation',
        params: {'p_invitation_id': invitationId},
      ),
    );

    return result == true;
  }

  // ============================================================
  // REJECT INVITATION
  // ============================================================

  Future<bool> rejectCommunityInvitation(String invitationId) async {
    final result = await SupabaseService.guard(
      () => _db.rpc(
        'reject_community_invitation',
        params: {'p_invitation_id': invitationId},
      ),
    );

    return result == true;
  }

  // ============================================================
  // GET CURRENT USER'S ROLE
  // ============================================================

  Future<String?> getMyCommunityRole(String communityId) async {
    final userId = _currentEvgId;

    final row = await SupabaseService.guard(
      () => _db
          .from(_roles)
          .select('role')
          .eq('community_id', communityId)
          .eq('user_id', userId)
          .maybeSingle(),
    );

    return row?['role'] as String?;
  }

  // ============================================================
  // GET COMMUNITY MEMBERS WITH PROFILES AND ROLES
  // ============================================================

  Future<List<Map<String, dynamic>>> getCommunityMembers(
    String communityId,
  ) async {
    final memberships = await SupabaseService.guard(
      () => _db
          .from(_members)
          .select('community_id, user_id')
          .eq('community_id', communityId),
    );

    if (memberships.isEmpty) return [];

    final userIds = memberships.map((row) => row['user_id'] as String).toList();

    final profiles = await _getProfilesByIds(userIds);

    final roleRows = await SupabaseService.guard(
      () => _db
          .from(_roles)
          .select('user_id, role, assigned_by, assigned_at')
          .eq('community_id', communityId)
          .inFilter('user_id', userIds),
    );

    final profileMap = {
      for (final profile in profiles) profile['user_id'] as String: profile,
    };

    final roleMap = {
      for (final role in roleRows) role['user_id'] as String: role,
    };

    return memberships.map((membership) {
      final userId = membership['user_id'] as String;
      final role = roleMap[userId];

      return {
        ...membership,
        'profile': profileMap[userId],
        'role': role?['role'] ?? 'member',
        'assigned_by': role?['assigned_by'],
        'assigned_at': role?['assigned_at'],
      };
    }).toList();
  }

  // ============================================================
  // ASSIGN COMMUNITY MEMBER ROLE
  // ============================================================

  Future<bool> assignCommunityMemberRole({
    required String communityId,
    required String targetUserId,
    required String newRole,
  }) async {
    const allowedRoles = ['admin', 'sub_admin', 'moderator', 'member'];

    if (!allowedRoles.contains(newRole)) {
      throw ArgumentError('Invalid community role.');
    }

    final result = await SupabaseService.guard(
      () => _db.rpc(
        'assign_community_member_role',
        params: {
          'p_community_id': communityId,
          'p_target_user_id': targetUserId,
          'p_new_role': newRole,
        },
      ),
    );

    return result == true;
  }

  // ============================================================
  // REMOVE COMMUNITY MEMBER
  // ============================================================

  Future<bool> removeCommunityMember({
    required String communityId,
    required String targetUserId,
  }) async {
    final result = await SupabaseService.guard(
      () => _db.rpc(
        'remove_community_member',
        params: {
          'p_community_id': communityId,
          'p_target_user_id': targetUserId,
        },
      ),
    );

    return result == true;
  }

  // ============================================================
  // LEAVE COMMUNITY
  // ============================================================

  Future<bool> leaveCommunity({
    required String communityId,
    required String userId,
  }) async {
    if (!_isCurrentUser(userId)) return false;

    final rows = await SupabaseService.guard(
      () => _db
          .from(_members)
          .delete()
          .eq('community_id', communityId)
          .eq('user_id', userId)
          .select('community_id'),
    );

    return rows.isNotEmpty;
  }

  // ============================================================
  // DELETE COMMUNITY
  // ============================================================

  Future<bool> deleteCommunity({
    required String communityId,
    required String creatorUserId,
  }) async {
    if (!_isCurrentUser(creatorUserId)) return false;

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .delete()
          .eq('community_id', communityId)
          .eq('creator_user_id', creatorUserId)
          .select('community_id'),
    );

    return rows.isNotEmpty;
  }

  // ============================================================
  // INTERNAL: FETCH PROFILES
  // ============================================================

  Future<List<Map<String, dynamic>>> _getProfilesByIds(
    List<String> userIds,
  ) async {
    if (userIds.isEmpty) return [];

    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc(
        'get_public_profiles',
        params: {'p_user_ids': userIds},
      ),
    );

    if (result is! List) return [];
    return result
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  // ============================================================
  // INTERNAL: LIST HELPER
  // ============================================================

  Future<List<CommunityModel>> _list(
    Future<List<Map<String, dynamic>>> query,
  ) async {
    final rows = await SupabaseService.guard(() => query);

    return rows.map(_fromRow).toList();
  }

  // ============================================================
  // DATABASE ROW TO COMMUNITY MODEL
  // ============================================================

  CommunityModel _fromRow(Map<String, dynamic> row) {
    final members = (row['community_members'] as List? ?? const [])
        .map((member) => (member as Map)['user_id'] as String)
        .toList();

    final map = RowMapper.fromRow(
      Map<String, dynamic>.of(row)..remove('community_members'),
    );

    map['memberIds'] = members;

    return CommunityModel.fromMap(map);
  }
}
