import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../services/user_profile_service.dart';

class PublicUserProfileScreen extends StatefulWidget {
  final String userEvgId;

  const PublicUserProfileScreen({super.key, required this.userEvgId});

  @override
  State<PublicUserProfileScreen> createState() =>
      _PublicUserProfileScreenState();
}

class _PublicUserProfileScreenState extends State<PublicUserProfileScreen> {
  final UserProfileService _service = UserProfileService.instance;

  UserProfileInfo? profile;

  bool isLoading = true;
  bool isFollowing = false;
  bool isPending = false;
  bool isProcessing = false;

  int followersCount = 0;
  int followingCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final results = await Future.wait([
        _service.getProfileByEvgId(widget.userEvgId),
        _service.isFollowing(widget.userEvgId),
        _service.getFollowersCount(widget.userEvgId),
        _service.getFollowingCount(widget.userEvgId),
      ]);

      if (!mounted) return;

      setState(() {
        profile = results[0] as UserProfileInfo?;
        isFollowing = results[1] as bool;
        followersCount = results[2] as int;
        followingCount = results[3] as int;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> _followAction() async {
    if (profile == null || isProcessing) return;

    setState(() => isProcessing = true);

    try {
      if (isFollowing) {
        await _service.unfollowUser(widget.userEvgId);

        if (!mounted) return;

        setState(() {
          isFollowing = false;
          followersCount = (followersCount - 1).clamp(0, 999999);
        });

        _showMessage('You unfollowed ${profile!.name}.');
      } else {
        await _service.followUser(widget.userEvgId);

        if (!mounted) return;

        if (profile!.isPrivate) {
          setState(() => isPending = true);
          _showMessage('Follow request sent.');
        } else {
          setState(() {
            isFollowing = true;
            followersCount++;
          });
          _showMessage('You are now following ${profile!.name}.');
        }
      }
    } catch (e, stackTrace) {
      debugPrint('PUBLIC PROFILE FOLLOW ERROR: $e');
      debugPrint('STACK TRACE: $stackTrace');

      if (mounted) {
        _showMessage('Follow failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() => isProcessing = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  ImageProvider? _profileImage() {
    final path = profile?.imagePath ?? '';

    if (path.isEmpty) return null;

    final file = File(path);
    if (file.existsSync()) return FileImage(file);

    return null;
  }

  String get _initials {
    final name = profile?.name.trim() ?? '';
    if (name.isEmpty) return 'U';

    final parts = name.split(RegExp(r'\s+'));

    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : profile == null
          ? _buildErrorState()
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _buildProfileCard(colors),
                  const SizedBox(height: 20),
                  _buildFollowStats(colors),
                  const SizedBox(height: 22),
                  if (profile!.isPrivate && !isFollowing)
                    _buildPrivateMessage(colors)
                  else
                    _buildMemberMessage(colors),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileCard(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.78),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 48,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            backgroundImage: _profileImage(),
            child: _profileImage() == null
                ? Text(
                    _initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 14),
          Text(
            profile!.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            profile!.username.isNotEmpty
                ? '@${profile!.username}'
                : 'Event.Go Member',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              profile!.isPrivate ? 'PRIVATE ACCOUNT' : 'PUBLIC ACCOUNT',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: isProcessing || isPending ? null : _followAction,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                disabledForegroundColor: AppColors.primary,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: isProcessing
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      isFollowing
                          ? 'Following'
                          : isPending
                          ? 'Request Sent'
                          : profile!.isPrivate
                          ? 'Request to Follow'
                          : 'Follow',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowStats(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 19),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(child: _statItem('Followers', followersCount)),
          Container(height: 42, width: 1, color: colors.outlineVariant),
          Expanded(child: _statItem('Following', followingCount)),
        ],
      ),
    );
  }

  Widget _statItem(String label, int count) {
    return Column(
      children: [
        Text(
          '$count',
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildPrivateMessage(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 42,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          const Text(
            'This account is private',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 7),
          Text(
            'Follow this account to see more of their profile.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberMessage(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.verified_user_outlined,
            color: AppColors.primary,
            size: 25,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Event.Go Member',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_off_outlined, size: 55),
            const SizedBox(height: 12),
            const Text(
              'Profile unavailable',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () {
                setState(() => isLoading = true);
                _loadProfile();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
