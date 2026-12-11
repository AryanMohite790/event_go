import '../../../core/services/local_storage_service.dart';

class UserProfileInfo {
  final String name, imagePath, email, phone, evgId;
  const UserProfileInfo(
      {required this.name,
      this.imagePath = '',
      this.email = '',
      this.phone = '',
      this.evgId = ''});
  Map<String, dynamic> toMap() => {
        'name': name,
        'imagePath': imagePath,
        'email': email,
        'phone': phone,
        'evgId': evgId
      };
  factory UserProfileInfo.fromMap(Map<String, dynamic> data) => UserProfileInfo(
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      evgId: data['evgId'] as String? ?? '',
      imagePath: data['imagePath'] as String? ?? '');
}

class UserProfileService {
  UserProfileService._internal();
  static final UserProfileService instance = UserProfileService._internal();
  static const _key = 'user_profiles';
  final _storage = LocalStorageService.instance;
  final Map<String, UserProfileInfo> _profiles = {};

  UserProfileInfo? getProfile(String userId) => _profiles[userId];
  Future<String> getEvgId(String firebaseUid) async {
    final profile = await _load(firebaseUid);
    if (profile == null || profile.evgId.isEmpty) {
      throw Exception('EVG ID not found in local profile.');
    }
    return profile.evgId;
  }

  Future<UserProfileInfo> createOrGetProfile(
      {required String firebaseUid,
      required String name,
      required String email,
      required String phone}) async {
    final existing = await _load(firebaseUid, required: false);
    final profile = existing ??
        UserProfileInfo(
            name: name,
            email: email,
            phone: phone,
            evgId: 'EVG-${firebaseUid.toUpperCase()}');
    _profiles[firebaseUid] = profile;
    if (existing == null) await _persist(firebaseUid, profile);
    return profile;
  }

  Future<void> updateLocalProfile(
      {required String firebaseUid,
      required String name,
      required String email,
      required String phone,
      String? imagePath}) async {
    final old = await _load(firebaseUid, required: false);
    final profile = UserProfileInfo(
        name: name,
        email: email,
        phone: phone,
        evgId: old?.evgId ?? 'EVG-${firebaseUid.toUpperCase()}',
        imagePath: imagePath ?? old?.imagePath ?? '');
    _profiles[firebaseUid] = profile;
    await _persist(firebaseUid, profile);
  }

  Future<UserProfileInfo?> _load(String id, {bool required = true}) async {
    if (_profiles.containsKey(id)) return _profiles[id];
    Map<String, dynamic>? map;
    for (final row in _storage.getData(_key)) {
      if (row['userId'] == id) {
        map = row;
        break;
      }
    }
    if (map == null) {
      if (required) throw Exception('User profile not found on this device.');
      return null;
    }
    final p = UserProfileInfo.fromMap(
        Map<String, dynamic>.from(map['profile'] as Map));
    _profiles[id] = p;
    return p;
  }

  Future<void> _persist(String id, UserProfileInfo profile) async =>
      _storage.updateData(_key, (items) {
        final i = items.indexWhere((m) => m['userId'] == id);
        final row = {'userId': id, 'profile': profile.toMap()};
        if (i < 0) {
          items.add(row);
        } else {
          items[i] = row;
        }
      });
}
