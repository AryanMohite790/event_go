class CommunityModel {
  final String communityId;
  final String creatorUserId;
  final String name;
  final String description;
  final String category;
  final DateTime createdAt;
  final List<String> memberIds;

  const CommunityModel({
    required this.communityId,
    required this.creatorUserId,
    required this.name,
    required this.description,
    required this.category,
    required this.createdAt,
    this.memberIds = const [],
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
    );
  }

  CommunityModel copyWith({
    String? name,
    String? description,
    String? category,
    List<String>? memberIds,
  }) {
    return CommunityModel(
      communityId: communityId,
      creatorUserId: creatorUserId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      createdAt: createdAt,
      memberIds: memberIds ?? this.memberIds,
    );
  }
}
