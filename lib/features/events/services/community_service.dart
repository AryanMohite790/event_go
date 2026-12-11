import '../../../core/services/local_storage_service.dart';
import '../models/community_model.dart';

class CommunityService {
  CommunityService._internal();
  static final CommunityService instance = CommunityService._internal();
  static const _key = 'communities';
  final _storage = LocalStorageService.instance;

  String _generateCommunityId() =>
      'COM-${DateTime.now().microsecondsSinceEpoch}';

  Future<CommunityModel> createCommunity({
    required String creatorUserId,
    required String name,
    required String description,
    required String category,
  }) async {
    if (creatorUserId.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('Creator ID and community name are required.');
    }
    final community = CommunityModel(
      communityId: _generateCommunityId(),
      creatorUserId: creatorUserId,
      name: name.trim(),
      description: description.trim(),
      category: category.trim(),
      createdAt: DateTime.now(),
      memberIds: [creatorUserId],
    );
    await _storage.updateData(_key, (items) => items.add(community.toMap()));
    return community;
  }

  Future<List<CommunityModel>> getAllCommunities() async =>
      _read()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<CommunityModel?> getCommunityById(String communityId) async {
    for (final community in _read()) {
      if (community.communityId == communityId) return community;
    }
    return null;
  }

  Future<List<CommunityModel>> getCommunitiesByCreator(String userId) async =>
      _read().where((community) => community.creatorUserId == userId).toList();

  Future<List<CommunityModel>> getCommunitiesByMember(String userId) async =>
      _read()
          .where((community) => community.memberIds.contains(userId))
          .toList();

  Future<bool> updateCommunity(
          {required String communityId,
          required String creatorUserId,
          required CommunityModel updatedCommunity}) async =>
      _storage.updateData(_key, (items) {
        final i =
            items.indexWhere((item) => item['communityId'] == communityId);
        if (i < 0 ||
            updatedCommunity.communityId != communityId ||
            updatedCommunity.creatorUserId != creatorUserId ||
            updatedCommunity.name.trim().isEmpty ||
            items[i]['creatorUserId'] != creatorUserId) {
          return false;
        }
        items[i] = CommunityModel.fromMap(items[i])
            .copyWith(
                name: updatedCommunity.name.trim(),
                description: updatedCommunity.description.trim(),
                category: updatedCommunity.category.trim())
            .toMap();
        return true;
      });

  Future<bool> joinCommunity(
          {required String communityId, required String userId}) async =>
      _storage.updateData(_key, (items) {
        final i =
            items.indexWhere((item) => item['communityId'] == communityId);
        if (i < 0 || userId.trim().isEmpty) return false;
        final community = CommunityModel.fromMap(items[i]);
        if (community.memberIds.contains(userId)) return false;
        items[i] = community
            .copyWith(memberIds: [...community.memberIds, userId]).toMap();
        return true;
      });

  Future<bool> leaveCommunity(
          {required String communityId, required String userId}) async =>
      _storage.updateData(_key, (items) {
        final i =
            items.indexWhere((item) => item['communityId'] == communityId);
        if (i < 0) return false;
        final community = CommunityModel.fromMap(items[i]);
        if (community.creatorUserId == userId ||
            !community.memberIds.contains(userId)) {
          return false;
        }
        items[i] = community
            .copyWith(
                memberIds:
                    community.memberIds.where((id) => id != userId).toList())
            .toMap();
        return true;
      });

  Future<bool> deleteCommunity(
          {required String communityId, required String creatorUserId}) async =>
      _storage.updateData(_key, (items) {
        final i =
            items.indexWhere((item) => item['communityId'] == communityId);
        if (i < 0 || items[i]['creatorUserId'] != creatorUserId) return false;
        items.removeAt(i);
        return true;
      });

  List<CommunityModel> _read() =>
      _storage.getData(_key).map(CommunityModel.fromMap).toList();
}
