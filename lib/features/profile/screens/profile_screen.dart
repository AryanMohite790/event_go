import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../authentication/screens/login_screen.dart';
import '../../certificates/screens/my_certificates_screen.dart';
import '../../events/screens/create_community_screen.dart';
import '../../notifications/screens/notification_settings_screen.dart';
import '../services/user_profile_service.dart';
import 'connections_screen.dart';
import 'edit_profile_screen.dart';
import 'help_support_screen.dart';
import 'privacy_security_screen.dart';
import '../../posts/screens/posts_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String name;
  final String email;
  final String phone;

  const ProfileScreen({
    super.key,
    this.name = 'Your Name',
    this.email = 'Not added yet',
    this.phone = 'Not added yet',
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserProfileService _profileService = UserProfileService.instance;

  String currentName = '';
  String currentEmail = '';
  String currentPhone = '';
  String currentUsername = '';
  String currentImagePath = '';
  String userId = '';

  int followersCount = 0;
  int followingCount = 0;
  List<Map<String, dynamic>> profilePosts = [];
  bool postsLoading = true;

  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // LOAD PROFILE AND CONNECTION COUNTS
  Future<void> _loadProfile() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        if (mounted) {
          setState(() { isLoading = false; postsLoading = false; });
        }
        return;
      }

      final profile = await _profileService.createOrGetProfile(
        firebaseUid: user.id,
        name: widget.name,
        email: user.email ?? widget.email,
        phone: widget.phone,
      );

      final counts = await Future.wait([
        _profileService.getFollowersCount(profile.evgId),
        _profileService.getFollowingCount(profile.evgId),
      ]);

      List<Map<String, dynamic>> loadedPosts = [];
      try {
        final rows = await Supabase.instance.client
            .from('posts')
            .select('id, caption, media_path, created_at')
            .eq('user_id', profile.evgId)
            .order('created_at', ascending: false)
            .limit(90);
        loadedPosts = List<Map<String, dynamic>>.from(rows);
        await Future.wait(loadedPosts.map((post) async {
          final mediaPath = post['media_path']?.toString() ?? '';
          if (mediaPath.isEmpty) return;
          try {
            post['media_url'] = await Supabase.instance.client.storage
                .from('post-media')
                .createSignedUrl(mediaPath, 3600);
          } catch (error) {
            debugPrint('PROFILE POST IMAGE ERROR: $error');
          }
        }));
      } catch (error) {
        debugPrint('PROFILE POSTS LOAD ERROR: $error');
      }

      if (!mounted) return;

      setState(() {
        currentName = profile.name;
        currentEmail = profile.email;
        currentPhone = profile.phone;
        currentUsername = profile.username;
        currentImagePath = profile.imagePath;
        userId = profile.evgId;

        followersCount = counts[0];
        followingCount = counts[1];
        profilePosts = loadedPosts;
        postsLoading = false;

        isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('PROFILE LOAD ERROR: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() => isLoading = false);
      _showMessage('Unable to load your profile. Please try again.');
    }
  }

  // REFRESH CONNECTION COUNTS
  Future<void> _refreshConnectionCounts() async {
    if (userId.isEmpty) return;

    try {
      final counts = await Future.wait([
        _profileService.getFollowersCount(userId),
        _profileService.getFollowingCount(userId),
      ]);

      if (!mounted) return;

      setState(() {
        followersCount = counts[0];
        followingCount = counts[1];
      });
    } catch (e, stackTrace) {
      debugPrint('CONNECTION COUNT ERROR: $e');
      debugPrint('$stackTrace');

      if (mounted) {
        _showMessage('Unable to refresh connection counts.');
      }
    }
  }

  // OPEN FOLLOWERS OR FOLLOWING
  Future<void> _openConnections({required bool showFollowers}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ConnectionsScreen(userEvgId: userId, showFollowers: showFollowers),
      ),
    );

    if (!mounted) return;

    await _refreshConnectionCounts();
  }

  // OPEN MY POSTS AND REFRESH THE PROFILE GRID WHEN RETURNING.
  Future<void> _openMyPosts() async {
    if (userId.isEmpty) {
      _showMessage('Unable to identify your account. Please try again.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PostsScreen(currentEvgId: userId)),
    );
    if (mounted) await _loadProfile();
  }

  // OPEN MY CERTIFICATES
  void _openMyCertificates() {
    if (userId.isEmpty) {
      _showMessage('Unable to identify your account. Please try again.');
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MyCertificatesScreen(userId: userId)),
    );
  }

  // CREATE COMMUNITY
  Future<void> _openCreateCommunity() async {
    if (userId.isEmpty) {
      _showMessage('Unable to identify your account. Please try again.');
      return;
    }

    final community = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateCommunityScreen(currentUserId: userId),
      ),
    );

    if (!mounted) return;

    if (community != null) {
      _showMessage('Your community has been created successfully!');
    }
  }

  // CONNECTION STATS
  Widget _buildConnectionStats(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _connectionItem(
              'Followers',
              followersCount,
              () => _openConnections(showFollowers: true),
            ),
          ),
          Container(height: 42, width: 1, color: colors.outlineVariant),
          Expanded(
            child: _connectionItem(
              'Following',
              followingCount,
              () => _openConnections(showFollowers: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectionItem(String label, int count, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          Text(
            '$count',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // EDIT PROFILE
  Future<void> _openEditProfile() async {
    final result = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          name: currentName,
          username: currentUsername,
          email: currentEmail,
          phone: currentPhone,
          imagePath: currentImagePath,
        ),
      ),
    );

    if (result == null || !mounted) return;

    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) return;

      await _profileService.updateLocalProfile(
        firebaseUid: user.id,
        name: result['name'] ?? currentName,
        username: result['username'] ?? currentUsername,
        email: currentEmail,
        phone: result['phone'] ?? currentPhone,
        imagePath: result['imagePath'] ?? currentImagePath,
      );

      if (!mounted) return;

      setState(() {
        currentName = result['name'] ?? currentName;
        currentUsername = result['username'] ?? currentUsername;
        currentPhone = result['phone'] ?? currentPhone;
        currentImagePath = result['imagePath'] ?? currentImagePath;
      });

      _showMessage('Profile updated successfully.');
    } catch (e, stackTrace) {
      debugPrint('PROFILE UPDATE ERROR: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      _showMessage('Could not update profile. Please try again.');
    }
  }

  // COPY EVG ID
  Future<void> _copyEvgId() async {
    if (userId.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: userId));

    if (!mounted) return;

    _showMessage('EVG ID copied successfully.');
  }

  // NOTIFICATIONS
  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationSettingsScreen()),
    );
  }

  // PRIVACY AND SECURITY
  void _openPrivacySecurity() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrivacySecurityScreen()),
    );
  }

  // HELP AND SUPPORT
  void _openHelpSupport() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
    );
  }

  // FIND FRIENDS
  Future<void> _openFindFriends() async {
    final searchController = TextEditingController();

    List<Map<String, dynamic>> results = [];
    bool searching = false;
    bool searched = false;
    String? errorMessage;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> searchUsers() async {
              final query = searchController.text
                  .trim()
                  .replaceFirst('@', '')
                  .toLowerCase();

              if (query.isEmpty) {
                setDialogState(() {
                  results = [];
                  searched = false;
                  errorMessage = 'Enter a username to search.';
                });
                return;
              }

              setDialogState(() {
                searching = true;
                searched = true;
                errorMessage = null;
                results = [];
              });

              try {
                final response = await Supabase.instance.client
                    .from('profiles')
                    .select('user_id, name, username, is_private')
                    .ilike('username', query)
                    .limit(10);

                final foundUsers = List<Map<String, dynamic>>.from(response);

                foundUsers.removeWhere(
                  (profile) => profile['user_id'] == userId,
                );

                setDialogState(() {
                  results = foundUsers;
                  searching = false;
                });
              } catch (e, stackTrace) {
                debugPrint('FRIEND SEARCH ERROR: $e');
                debugPrint('$stackTrace');

                setDialogState(() {
                  searching = false;
                  errorMessage = 'Unable to search right now: $e';
                });
              }
            }

            return AlertDialog(
              title: const Text(
                'Find Friends',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => searchUsers(),
                      decoration: InputDecoration(
                        hintText: 'Enter username',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 220,
                      child: searching
                          ? const Center(child: CircularProgressIndicator())
                          : errorMessage != null
                          ? Center(
                              child: SingleChildScrollView(
                                child: Text(
                                  errorMessage!,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : !searched
                          ? const Center(
                              child: Text(
                                'Search for people by username.',
                                textAlign: TextAlign.center,
                              ),
                            )
                          : results.isEmpty
                          ? const Center(child: Text('No users found.'))
                          : ListView.separated(
                              itemCount: results.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final profile = results[index];

                                final name =
                                    profile['name']?.toString() ??
                                    'Event.Go User';

                                final username =
                                    profile['username']?.toString() ?? '';

                                final evgId =
                                    profile['user_id']?.toString() ?? '';

                                final isPrivate = profile['is_private'] == true;

                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.primary
                                        .withValues(alpha: 0.12),
                                    child: Icon(
                                      Icons.person_outline,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  title: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text('@$username'),
                                  trailing: IconButton(
                                    tooltip: 'Follow',
                                    icon: Icon(
                                      Icons.person_add_alt_1,
                                      color: AppColors.primary,
                                    ),
                                    onPressed: () async {
                                      try {
                                        await _profileService.followUser(evgId);

                                        if (!dialogContext.mounted) {
                                          return;
                                        }

                                        Navigator.pop(dialogContext);

                                        _showMessage(
                                          isPrivate
                                              ? 'Follow request sent.'
                                              : 'You are now following $name.',
                                        );

                                        await _refreshConnectionCounts();
                                      } catch (e, stackTrace) {
                                        debugPrint('PROFILE FOLLOW ERROR: $e');
                                        debugPrint('$stackTrace');

                                        if (!dialogContext.mounted) {
                                          return;
                                        }

                                        _showMessage('Follow failed: $e');
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Close'),
                ),
                FilledButton(
                  onPressed: searching ? null : searchUsers,
                  child: const Text('Search'),
                ),
              ],
            );
          },
        );
      },
    );

    searchController.dispose();
  }

  // LOGOUT
  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to log out of your Event.Go account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !mounted) return;

    try {
      await Supabase.instance.client.auth.signOut();
      _profileService.clearCache();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (e, stackTrace) {
      debugPrint('LOGOUT ERROR: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      _showMessage('Logout failed. Please try again.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  // PROFILE IMAGE
  ImageProvider? _profileImage() {
    if (currentImagePath.isEmpty) return null;

    final file = File(currentImagePath);

    if (file.existsSync()) {
      return FileImage(file);
    }

    return null;
  }

  String get _initials {
    final parts = currentName.trim().split(RegExp(r'\s+'));

    if (parts.isEmpty || parts.first.isEmpty) return 'U';

    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openSettingsPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _buildSettingsPage()),
    );
  }

  Widget _buildSettingsPage() {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
        children: [
          _sectionTitle('ACCOUNT'),
          const SizedBox(height: 10),
          _buildEvgIdCard(colors),
          const SizedBox(height: 12),
          _buildPersonalInfoCard(colors),
          const SizedBox(height: 24),
          _sectionTitle('YOUR EVENT.GO'),
          const SizedBox(height: 10),
          _buildSettingsCard(colors, items: [
            _SettingItem(
              icon: Icons.workspace_premium_outlined,
              title: 'My Certificates',
              subtitle: 'View your event certificates and achievements',
              onTap: _openMyCertificates,
            ),
            _SettingItem(
              icon: Icons.people_alt_outlined,
              title: 'Find Friends',
              subtitle: 'Discover people on Event.Go',
              onTap: _openFindFriends,
            ),
            _SettingItem(
              icon: Icons.add_business_rounded,
              title: 'Create Community',
              subtitle: 'Bring people together around shared interests',
              onTap: _openCreateCommunity,
            ),
          ]),
          const SizedBox(height: 24),
          _sectionTitle('PREFERENCES'),
          const SizedBox(height: 10),
          _buildSettingsCard(colors, items: [
            _SettingItem(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: 'Manage your notification preferences',
              onTap: _openNotifications,
            ),
            _SettingItem(
              icon: Icons.lock_outline_rounded,
              title: 'Privacy & Security',
              subtitle: 'Control your account privacy',
              onTap: _openPrivacySecurity,
            ),
          ]),
          const SizedBox(height: 24),
          _sectionTitle('SUPPORT'),
          const SizedBox(height: 10),
          _buildSettingsCard(colors, items: [
            _SettingItem(
              icon: Icons.help_outline_rounded,
              title: 'Help & Support',
              subtitle: 'FAQs and contact information',
              onTap: _openHelpSupport,
            ),
          ]),
          const SizedBox(height: 26),
          _buildLogoutButton(),
        ],
      ),
    );
  }

  Widget _buildPostsGrid(ColorScheme colors) {
    if (postsLoading) {
      return const Padding(
        padding: EdgeInsets.all(35),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (profilePosts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.outlineVariant.withValues(alpha: .6)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Icon(Icons.grid_on_rounded, size: 38, color: colors.onSurfaceVariant),
            const SizedBox(height: 10),
            const Text('No posts yet', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(
              'Your photos and shared moments will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _openMyPosts,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Create your first post'),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: profilePosts.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 3,
        mainAxisSpacing: 3,
        childAspectRatio: 1,
      ),
      itemBuilder: (context, index) {
        final post = profilePosts[index];
        final imageUrl = post['media_url']?.toString() ?? '';
        return InkWell(
          onTap: _openMyPosts,
          child: Container(
            color: colors.surfaceContainerHighest,
            child: imageUrl.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        post['caption']?.toString() ?? 'Post',
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          currentUsername.isNotEmpty ? currentUsername : 'My Profile',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: isLoading ? null : _openSettingsPage,
            icon: const Icon(Icons.menu_rounded),
          ),
          IconButton(
            tooltip: 'Edit profile',
            onPressed: isLoading ? null : _openEditProfile,
            icon: const Icon(Icons.edit_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : userId.isEmpty
              ? _buildErrorState()
              : RefreshIndicator(
                  onRefresh: _loadProfile,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 43,
                            backgroundColor: AppColors.primary.withValues(alpha: .12),
                            backgroundImage: _profileImage(),
                            child: _profileImage() == null
                                ? Text(
                                    _initials,
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 25,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  currentName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  currentUsername.isNotEmpty
                                      ? '@$currentUsername'
                                      : 'Event.Go member',
                                  style: TextStyle(color: colors.onSurfaceVariant),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 36,
                                  child: OutlinedButton(
                                    onPressed: _openEditProfile,
                                    child: const Text('Edit profile'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      _buildConnectionStats(colors),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Posts',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            '${profilePosts.length}',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Open posts',
                            onPressed: _openMyPosts,
                            icon: const Icon(Icons.open_in_new_rounded, size: 19),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildPostsGrid(colors),
                    ],
                  ),
                ),
    );
  }

  // ERROR STATE
  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_circle_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            const Text(
              'Profile unavailable',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'We could not load your profile. Please check your connection and try again.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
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

  // PROFILE HEADER
  Widget _buildProfileHeader(ColorScheme colors) {
    return Container(
      width: double.infinity,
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
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 39,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                backgroundImage: _profileImage(),
                child: _profileImage() == null
                    ? Text(
                        _initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      currentUsername.isNotEmpty
                          ? '@$currentUsername'
                          : 'Event.Go Member',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'EVENT.GO MEMBER',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Divider(color: Colors.white.withValues(alpha: 0.25), height: 1),
          const SizedBox(height: 15),
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Your Event.Go identity',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 14,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // EVG ID CARD
  Widget _buildEvgIdCard(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.badge_outlined, color: AppColors.primary),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR EVG ID',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  userId,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy EVG ID',
            onPressed: _copyEvgId,
            icon: Icon(Icons.copy_rounded, color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  // PERSONAL INFORMATION
  Widget _buildPersonalInfoCard(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          _infoRow(
            icon: Icons.person_outline_rounded,
            label: 'Full Name',
            value: currentName,
          ),
          _infoDivider(colors),
          _infoRow(
            icon: Icons.alternate_email_rounded,
            label: 'Username',
            value: currentUsername.isNotEmpty
                ? '@$currentUsername'
                : 'Not added yet',
          ),
          _infoDivider(colors),
          _infoRow(
            icon: Icons.email_outlined,
            label: 'Email Address',
            value: currentEmail,
          ),
          _infoDivider(colors),
          _infoRow(
            icon: Icons.phone_outlined,
            label: 'Phone Number',
            value: currentPhone.isNotEmpty ? currentPhone : 'Not added yet',
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.onSurfaceVariant),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isEmpty ? 'Not added yet' : value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoDivider(ColorScheme colors) {
    return Divider(
      height: 1,
      color: colors.outlineVariant.withValues(alpha: 0.5),
    );
  }

  // SECTION TITLE
  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  // SETTINGS CARD
  Widget _buildSettingsCard(
    ColorScheme colors, {
    required List<_SettingItem> items,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            _settingTile(items[i], colors),
            if (i != items.length - 1)
              Divider(
                height: 1,
                indent: 65,
                endIndent: 16,
                color: colors.outlineVariant.withValues(alpha: 0.5),
              ),
          ],
        ],
      ),
    );
  }

  Widget _settingTile(_SettingItem item, ColorScheme colors) {
    return ListTile(
      onTap: item.onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      leading: Container(
        height: 42,
        width: 42,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(item.icon, color: AppColors.primary, size: 21),
      ),
      title: Text(
        item.title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          item.subtitle,
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: colors.onSurfaceVariant,
      ),
    );
  }

  // LOGOUT BUTTON
  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _logout,
        icon: const Icon(Icons.logout_rounded),
        label: const Text(
          'Log Out',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red.shade600,
          side: BorderSide(color: Colors.red.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }
}

class _SettingItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}
