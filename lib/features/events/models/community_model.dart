class CommunityModel {
  final String communityId;
  final String creatorUserId;
  final String name;
  final String description;
  final String category;
  final DateTime createdAt;
  final List<String> memberIds;
  final bool isPublic;
  final String coverImageUrl;

  const CommunityModel({
    required this.communityId,
    required this.creatorUserId,
    required this.name,
    required this.description,
    required this.category,
    required this.createdAt,
    this.memberIds = const [],
    this.isPublic = true,
    this.coverImageUrl = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'communityId': communityId,
      'creatorUserId': creatorUserId,
      'name': name,
      'description': description,
      'category': category,
      'createdAt': createdAt.toIso8601String(),
      'memberIds': memberIds,
      'isPublic': isPublic,
      'coverImageUrl': coverImageUrl,
    };
  }

  factory CommunityModel.fromMap(Map<String, dynamic> map) {
    return CommunityModel(
      communityId: map['communityId'] as String,
      creatorUserId: map['creatorUserId'] as String,
      name: map['name'] as String,
      description: map['description'] as String,
      category: map['category'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String),
      memberIds: List<String>.from(map['memberIds'] ?? []),
      isPublic: map['isPublic'] as bool? ?? true,
      coverImageUrl: map['coverImageUrl'] as String? ?? '',
    );
  }

  CommunityModel copyWith({
    String? name,
    String? description,
    String? category,
    List<String>? memberIds,
    bool? isPublic,
    String? coverImageUrl,
  }) {
    return CommunityModel(
      communityId: communityId,
      creatorUserId: creatorUserId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      createdAt: createdAt,
      memberIds: memberIds ?? this.memberIds,
      isPublic: isPublic ?? this.isPublic,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
    );
  }
}
