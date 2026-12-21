import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../services/user_profile_service.dart';
import 'public_user_profile_screen.dart';

class ConnectionsScreen extends StatefulWidget {
  final String userEvgId;
  final bool showFollowers;

  const ConnectionsScreen({
    super.key,
    required this.userEvgId,
    this.showFollowers = true,
  });

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final UserProfileService _service = UserProfileService.instance;

  List<UserProfileInfo> users = [];
  bool isLoading = true;

  String get _title => widget.showFollowers ? 'Followers' : 'Following';

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      final result = widget.showFollowers
          ? await _service.getFollowers(widget.userEvgId)
          : await _service.getFollowing(widget.userEvgId);

      if (!mounted) return;

      setState(() {
        users = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  ImageProvider? _imageFor(UserProfileInfo user) {
    if (user.imagePath.isEmpty) return null;

    final file = File(user.imagePath);
    return file.existsSync() ? FileImage(file) : null;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));

    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _openProfile(UserProfileInfo user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicUserProfileScreen(userEvgId: user.evgId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadUsers,
              child: users.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.3,
                        ),
                        Icon(
                          Icons.people_outline_rounded,
                          size: 58,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: Text(
                            widget.showFollowers
                                ? 'No followers yet'
                                : 'You are not following anyone yet',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      itemCount: users.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 72),
                      itemBuilder: (context, index) {
                        final user = users[index];

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 7,
                          ),
                          leading: CircleAvatar(
                            radius: 25,
                            backgroundColor: AppColors.primary.withValues(
                              alpha: 0.12,
                            ),
                            backgroundImage: _imageFor(user),
                            child: _imageFor(user) == null
                                ? Text(
                                    _initials(user.name),
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          title: Text(
                            user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            user.username.isNotEmpty
                                ? '@${user.username}'
                                : 'Event.Go Member',
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.onSurfaceVariant,
                          ),
                          onTap: () => _openProfile(user),
                        );
                      },
                    ),
            ),
    );
  }
}
