class StoryModel {
  final String id;
  final String userId;
  final String mediaPath;
  final String mediaType;
  final String caption;
  final DateTime createdAt;
  final DateTime expiresAt;

  final String userName;
  final String username;
  final String profileImagePath;
  final String signedUrl;

  const StoryModel({
    required this.id,
    required this.userId,
    required this.mediaPath,
    required this.mediaType,
    required this.caption,
    required this.createdAt,
    required this.expiresAt,
    this.userName = '',
    this.username = '',
    this.profileImagePath = '',
    this.signedUrl = '',
  });

  bool get isVideo => mediaType == 'video';

  bool get isExpired => !expiresAt.isAfter(DateTime.now());

  factory StoryModel.fromMap(
    Map<String, dynamic> data, {
    String userName = '',
    String username = '',
    String profileImagePath = '',
    String signedUrl = '',
  }) {
    return StoryModel(
      id: data['id']?.toString() ?? '',
      userId: data['user_id']?.toString() ?? '',
      mediaPath: data['media_url']?.toString() ?? '',
      mediaType: data['media_type']?.toString() ?? 'image',
      caption: data['caption']?.toString() ?? '',
      createdAt: DateTime.parse(data['created_at'].toString()).toLocal(),
      expiresAt: DateTime.parse(data['expires_at'].toString()).toLocal(),
      userName: userName,
      username: username,
      profileImagePath: profileImagePath,
      signedUrl: signedUrl,
    );
  }

  StoryModel copyWith({
    String? userName,
    String? username,
    String? profileImagePath,
    String? signedUrl,
  }) {
    return StoryModel(
      id: id,
      userId: userId,
      mediaPath: mediaPath,
      mediaType: mediaType,
      caption: caption,
      createdAt: createdAt,
      expiresAt: expiresAt,
      userName: userName ?? this.userName,
      username: username ?? this.username,
      profileImagePath: profileImagePath ?? this.profileImagePath,
      signedUrl: signedUrl ?? this.signedUrl,
    );
  }
}

class StoryGroup {
  final String userId;
  final String userName;
  final String username;
  final String profileImagePath;
  final List<StoryModel> stories;

  const StoryGroup({
    required this.userId,
    required this.userName,
    required this.username,
    required this.profileImagePath,
    required this.stories,
  });

  bool get hasUnseenStories => stories.isNotEmpty;
}
