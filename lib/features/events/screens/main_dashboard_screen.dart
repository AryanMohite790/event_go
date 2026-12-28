import 'package:flutter/material.dart';

import '../../profile/services/user_profile_service.dart';
import '../../profile/screens/profile_screen.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../registration/screens/my_tickets_screen.dart';
import '../../registration/screens/registration_history_screen.dart';
import '../../messages/screens/messages_screen.dart';

import '../../stories/models/story_model.dart';
import '../../stories/services/story_service.dart';
import '../../stories/screens/add_story_screen.dart';
import '../../stories/screens/story_viewer_screen.dart';

import 'community_dashboard_screen.dart';
import 'events_dashboard_screen.dart';
import '../services/community_service.dart';
import '../services/event_service.dart';
import '../models/event_model.dart';

class MainDashboardScreen extends StatefulWidget {
  final String currentUserId;

  const MainDashboardScreen({super.key, required this.currentUserId});

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  int _selectedIndex = 0;

  late Future<String> _evgIdFuture;

  String? _communityFutureUserId;
  Future<dynamic>? _communitiesFuture;

  bool? _previousHasCommunity;

  @override
  void initState() {
    super.initState();
    _evgIdFuture = _loadEvgId();
  }

  Future<String> _loadEvgId() {
    return UserProfileService.instance.getEvgId(widget.currentUserId);
  }

  Future<dynamic> _loadCommunities(String evgId) {
    if (_communityFutureUserId != evgId || _communitiesFuture == null) {
      _communityFutureUserId = evgId;
      _communitiesFuture = CommunityService.instance.getCommunitiesByMember(
        evgId,
      );
    }

    return _communitiesFuture!;
  }

  void _refreshDashboard() {
    setState(() {
      _communitiesFuture = null;
      _communityFutureUserId = null;
      _evgIdFuture = _loadEvgId();
    });
  }

  void _openExtraScreen(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen)).then((
      _,
    ) {
      if (mounted) {
        setState(() {
          _communitiesFuture = null;
          _communityFutureUserId = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _evgIdFuture,
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (userSnapshot.hasError ||
            !userSnapshot.hasData ||
            userSnapshot.data!.isEmpty) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  const Text('Unable to load your profile.'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refreshDashboard,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final evgId = userSnapshot.data!;

        return FutureBuilder<dynamic>(
          future: _loadCommunities(evgId),
          builder: (context, communitySnapshot) {
            final hasCommunity =
                communitySnapshot.hasData &&
                communitySnapshot.data is List &&
                (communitySnapshot.data as List).isNotEmpty;

            if (_previousHasCommunity != null &&
                _previousHasCommunity != hasCommunity) {
              if (_previousHasCommunity! &&
                  !hasCommunity &&
                  _selectedIndex > 0) {
                _selectedIndex--;
              } else if (!_previousHasCommunity! &&
                  hasCommunity &&
                  _selectedIndex > 0) {
                _selectedIndex++;
              }
            }

            _previousHasCommunity = hasCommunity;

            final communityIndex = 1;
            final eventsIndex = hasCommunity ? 2 : 1;
            final profileIndex = hasCommunity ? 4 : 3;

            final pages = <Widget>[
              _HomeScreen(
                currentEvgId: evgId,
                onExploreEvents: () {
                  setState(() {
                    _selectedIndex = eventsIndex;
                  });
                },
                onCommunities: () {
                  if (hasCommunity) {
                    setState(() {
                      _selectedIndex = communityIndex;
                    });
                  } else {
                    _openExtraScreen(
                      CommunityDashboardScreen(currentUserId: evgId),
                    );
                  }
                },
                onMyTickets: () {
                  _openExtraScreen(MyTicketsScreen(currentUserId: evgId));
                },
                onHistory: () {
                  _openExtraScreen(
                    RegistrationHistoryScreen(currentUserId: evgId),
                  );
                },
                onNotifications: () {
                  _openExtraScreen(NotificationsScreen(currentUserId: evgId));
                },
                onProfile: () {
                  setState(() {
                    _selectedIndex = profileIndex;
                  });
                },
              ),
              if (hasCommunity) CommunityDashboardScreen(currentUserId: evgId),
              EventsDashboardScreen(currentUserId: evgId),
              const MessagesScreen(),
              const ProfileScreen(),
            ];

            final safeIndex =
                _selectedIndex >= 0 && _selectedIndex < pages.length
                ? _selectedIndex
                : 0;

            void changePage(int index) {
              if (index < 0 || index >= pages.length || index == _selectedIndex) {
                return;
              }
              setState(() => _selectedIndex = index);
            }

            return Scaffold(
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0;
                  if (velocity.abs() < 180) return;
                  // Swipe left = next tab; swipe right = previous tab.
                  changePage(velocity < 0 ? safeIndex + 1 : safeIndex - 1);
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: KeyedSubtree(
                    key: ValueKey<int>(safeIndex),
                    child: pages[safeIndex],
                  ),
                ),
              ),
              bottomNavigationBar: NavigationBar(
                height: 76,
                elevation: 8,
                labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                selectedIndex: safeIndex,
                onDestinationSelected: changePage,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Home',
                  ),
                  if (hasCommunity)
                    const NavigationDestination(
                      icon: Icon(Icons.groups_outlined),
                      selectedIcon: Icon(Icons.groups_rounded),
                      label: 'Community',
                    ),
                  const NavigationDestination(
                    icon: Icon(Icons.event_outlined),
                    selectedIcon: Icon(Icons.event_rounded),
                    label: 'Events',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline_rounded),
                    selectedIcon: Icon(Icons.chat_bubble_rounded),
                    label: 'Messages',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Profile',
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================
// HOME SCREEN
// ============================================================

class _HomeScreen extends StatefulWidget {
  final String currentEvgId;

  final VoidCallback onExploreEvents;
  final VoidCallback onCommunities;
  final VoidCallback onMyTickets;
  final VoidCallback onHistory;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  const _HomeScreen({
    required this.currentEvgId,
    required this.onExploreEvents,
    required this.onCommunities,
    required this.onMyTickets,
    required this.onHistory,
    required this.onNotifications,
    required this.onProfile,
  });

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  static const Color primaryColor = Color(0xFFF04465);

  final TextEditingController _searchController = TextEditingController();

  late Future<List<EventModel>> _eventsFuture;
  late Future<List<StoryGroup>> _storiesFuture;

  String _searchQuery = '';

  @override
  void initState() {
    super.initState();

    _eventsFuture = EventService.instance.getPublishedEvents();

    _storiesFuture = _loadStories();
  }

  Future<List<StoryGroup>> _loadStories() {
    return StoryService.instance.getActiveStoryGroups(
      currentEvgId: widget.currentEvgId,
    );
  }

  Future<void> _refreshStories() async {
    final future = _loadStories();

    setState(() {
      _storiesFuture = future;
    });

    try {
      await future;
    } catch (_) {}
  }

  Future<void> _openAddStory() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddStoryScreen(currentEvgId: widget.currentEvgId),
      ),
    );

    if (result == true && mounted) {
      await _refreshStories();
    }
  }

  Future<void> _openStory(StoryGroup group) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          storyGroup: group,
          currentEvgId: widget.currentEvgId,
        ),
      ),
    );

    if (result == true && mounted) {
      await _refreshStories();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshEvents() async {
    final future = EventService.instance.getPublishedEvents();

    final storiesFuture = _loadStories();

    setState(() {
      _eventsFuture = future;
      _storiesFuture = storiesFuture;
    });

    try {
      await Future.wait([future, storiesFuture]);
    } catch (_) {}
  }

  List<EventModel> _filterEvents(List<EventModel> events) {
    final now = DateTime.now();
    final query = _searchQuery.trim().toLowerCase();

    return events.where((event) {
      final isPublic = event.visibility == EventVisibility.public;

      final isUpcoming = event.endDate.isAfter(now);

      final matchesSearch =
          query.isEmpty ||
          event.title.toLowerCase().contains(query) ||
          event.category.toLowerCase().contains(query) ||
          event.venue.toLowerCase().contains(query) ||
          event.description.toLowerCase().contains(query);

      return isPublic && isUpcoming && matchesSearch;
    }).toList();
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour == 0
        ? 12
        : date.hour > 12
        ? date.hour - 12
        : date.hour;

    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'music':
      case 'concert':
      case 'entertainment':
        return const Color(0xFFEC4899);
      case 'sports':
        return const Color(0xFF0D9488);
      case 'education':
      case 'workshop':
        return const Color(0xFF3978D5);
      case 'technology':
        return const Color(0xFF2563EB);
      case 'social':
        return const Color(0xFFEA8A35);
      case 'business':
        return const Color(0xFF7656C8);
      default:
        return primaryColor;
    }
  }

  IconData _categoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'music':
      case 'concert':
      case 'entertainment':
        return Icons.music_note_rounded;
      case 'sports':
        return Icons.sports_basketball_rounded;
      case 'education':
      case 'workshop':
        return Icons.school_rounded;
      case 'technology':
        return Icons.computer_rounded;
      case 'social':
        return Icons.people_alt_rounded;
      case 'business':
        return Icons.business_center_rounded;
      default:
        return Icons.event_rounded;
    }
  }

  Widget _buildHeader(ThemeData theme) {
    return Row(
      children: [
        Container(
          height: 48,
          width: 48,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFF04465), Color(0xFFEC4899)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.20),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 29),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Event.Go',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              Text(
                'Your world of experiences',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: widget.onNotifications,
          style: IconButton.styleFrom(
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        const SizedBox(width: 5),
        IconButton(
          tooltip: 'Profile',
          onPressed: widget.onProfile,
          style: IconButton.styleFrom(
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
          icon: const Icon(Icons.person_outline_rounded),
        ),
      ],
    );
  }

  Widget _buildSearchField(ThemeData theme) {
    return TextField(
      controller: _searchController,
      cursorColor: theme.colorScheme.primary,
      style: TextStyle(
        color: theme.colorScheme.onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
        });
      },
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search events, categories or venues',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
                icon: const Icon(Icons.close_rounded),
              )
            : null,
      ),
    );
  }

  Widget _buildBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF04465), Color(0xFFEC4899)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'YOUR NEXT EXPERIENCE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 17),
          const Text(
            'Something exciting\nstarts here.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 29,
              height: 1.15,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 11),
          const Text(
            'Find events, meet people and make memories.',
            style: TextStyle(color: Colors.white, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: widget.onExploreEvents,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Explore Events'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: primaryColor,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStories(ThemeData theme) {
    return FutureBuilder<List<StoryGroup>>(
      future: _storiesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SizedBox(
            height: 104,
            child: Center(
              child: SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return SizedBox(
            height: 104,
            child: Center(
              child: TextButton.icon(
                onPressed: _refreshStories,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry loading stories'),
              ),
            ),
          );
        }

        final groups = snapshot.data ?? [];

        StoryGroup? ownGroup;

        for (final group in groups) {
          if (group.userId == widget.currentEvgId) {
            ownGroup = group;
            break;
          }
        }

        final otherGroups = groups
            .where((group) => group.userId != widget.currentEvgId)
            .toList();

        return SizedBox(
          height: 108,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _StoryBubble(
                title: 'Your story',
                imagePath: ownGroup?.profileImagePath ?? '',
                isOwn: true,
                hasStory: ownGroup != null,
                onTap: () {
                  if (ownGroup == null) {
                    _openAddStory();
                  } else {
                    _openStory(ownGroup);
                  }
                },
                onAdd: _openAddStory,
              ),
              ...otherGroups.map(
                (group) => _StoryBubble(
                  title: group.userName.isNotEmpty ? group.userName : 'Member',
                  imagePath: group.profileImagePath,
                  isOwn: false,
                  hasStory: true,
                  onTap: () => _openStory(group),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEventResults({
    required bool searchMode,
    required ThemeData theme,
  }) {
    return FutureBuilder<List<EventModel>>(
      future: _eventsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return _EventMessage(
            icon: Icons.wifi_off_rounded,
            message: 'Unable to load events.',
            buttonText: 'Try again',
            onPressed: _refreshEvents,
          );
        }

        final events = _filterEvents(snapshot.data ?? []);

        if (events.isEmpty) {
          return _EventMessage(
            icon: Icons.event_busy_rounded,
            message: searchMode
                ? 'No events found. Try another name, category or location.'
                : 'No upcoming public events yet.',
            buttonText: searchMode ? 'Clear search' : 'Explore Events',
            onPressed: searchMode
                ? () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                    });
                  }
                : widget.onExploreEvents,
          );
        }

        return Column(
          children: events
              .take(searchMode ? 10 : 5)
              .map(
                (event) => Padding(
                  padding: const EdgeInsets.only(bottom: 15),
                  child: _EventCard(
                    event: event,
                    dateText: _formatDate(event.startDate),
                    timeText: _formatTime(event.startDate),
                    color: _categoryColor(event.category),
                    icon: _categoryIcon(event.category),
                    onTap: widget.onExploreEvents,
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _sectionTitle(
    String title, {
    String? actionText,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
        ),
        if (actionText != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionText)),
      ],
    );
  }

  Widget _buildQuickAccess(ThemeData theme) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.groups_rounded,
                title: 'Communities',
                subtitle: 'Connect with people',
                color: const Color(0xFF665CE7),
                onTap: widget.onCommunities,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.event_available_rounded,
                title: 'My Events',
                subtitle: 'Explore experiences',
                color: const Color(0xFF0D9488),
                onTap: widget.onExploreEvents,
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.confirmation_number_rounded,
                title: 'My Tickets',
                subtitle: 'Your registrations',
                color: const Color(0xFFEA8A35),
                onTap: widget.onMyTickets,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.history_rounded,
                title: 'History',
                subtitle: 'Past registrations',
                color: const Color(0xFF3978D5),
                onTap: widget.onHistory,
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSearching = _searchQuery.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshEvents,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildHeader(theme),
                    const SizedBox(height: 29),

                    Text(
                      'Find your next\nbig experience.',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                        height: 1.15,
                      ),
                    ),

                    const SizedBox(height: 9),

                    Text(
                      'Discover events, meet new people and make memories.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 22),
                    _buildSearchField(theme),

                    if (isSearching) ...[
                      const SizedBox(height: 25),
                      _sectionTitle(
                        'Search results',
                        actionText: 'Explore all',
                        onAction: widget.onExploreEvents,
                      ),
                      const SizedBox(height: 13),
                      _buildEventResults(searchMode: true, theme: theme),
                    ],

                    if (!isSearching) ...[
                      const SizedBox(height: 25),
                      _buildBanner(),
                      const SizedBox(height: 29),

                      Row(
                        children: [
                          Expanded(child: _sectionTitle('Stories')),
                          IconButton(
                            tooltip: 'Refresh stories',
                            visualDensity: VisualDensity.compact,
                            onPressed: _refreshStories,
                            icon: const Icon(Icons.refresh_rounded, size: 21),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),
                      _buildStories(theme),
                      const SizedBox(height: 24),

                      _sectionTitle(
                        'Upcoming events',
                        actionText: 'See all',
                        onAction: widget.onExploreEvents,
                      ),

                      const SizedBox(height: 13),
                      _buildEventResults(searchMode: false, theme: theme),

                      const SizedBox(height: 23),
                      _sectionTitle('Quick access'),
                      const SizedBox(height: 15),
                      _buildQuickAccess(theme),
                      const SizedBox(height: 30),

                      Center(
                        child: Text(
                          'Made for experiences. Powered by people.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.7),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// STORY BUBBLE
// ============================================================

class _StoryBubble extends StatelessWidget {
  final String title;
  final String imagePath;
  final bool isOwn;
  final bool hasStory;
  final VoidCallback onTap;
  final VoidCallback? onAdd;

  const _StoryBubble({
    required this.title,
    required this.imagePath,
    required this.isOwn,
    required this.hasStory,
    required this.onTap,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final hasNetworkImage =
        imagePath.startsWith('https://') || imagePath.startsWith('http://');

    return SizedBox(
      width: 78,
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Column(
          children: [
            GestureDetector(
              onTap: onTap,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 64,
                    width: 64,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: hasStory
                          ? const LinearGradient(
                              colors: [
                                Color(0xFFF04465),
                                Color(0xFFFFA14A),
                                Color(0xFFEC4899),
                              ],
                            )
                          : null,
                      border: hasStory
                          ? null
                          : Border.all(
                              color: theme.colorScheme.outlineVariant,
                              width: 1.5,
                            ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.surfaceContainerHighest,
                      ),
                      child: ClipOval(
                        child: hasNetworkImage
                            ? Image.network(
                                imagePath,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _fallbackAvatar(),
                              )
                            : _fallbackAvatar(),
                      ),
                    ),
                  ),
                  if (isOwn)
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: GestureDetector(
                        onTap: onAdd,
                        child: Container(
                          height: 24,
                          width: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF04465),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.scaffoldBackgroundColor,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.add,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                fontWeight: isOwn ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackAvatar() {
    final initial = title.trim().isNotEmpty
        ? title.trim()[0].toUpperCase()
        : '?';

    return Center(
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.bold,
          color: Color(0xFFF04465),
        ),
      ),
    );
  }
}

// ============================================================
// EVENT CARD WITH REAL EVENT IMAGE
// ============================================================

class _EventCard extends StatelessWidget {
  final EventModel event;
  final String dateText;
  final String timeText;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _EventCard({
    required this.event,
    required this.dateText,
    required this.timeText,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imageUrl = event.imageUrl?.trim() ?? '';
    final hasImage = imageUrl.isNotEmpty;

    return Card(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 185,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage)
                    Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;

                        return Container(
                          color: color.withValues(alpha: 0.12),
                          alignment: Alignment.center,
                          child: CircularProgressIndicator(
                            value: progress.expectedTotalBytes != null
                                ? progress.cumulativeBytesLoaded /
                                      progress.expectedTotalBytes!
                                : null,
                            color: color,
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return _imagePlaceholder(color, icon);
                      },
                    )
                  else
                    _imagePlaceholder(color, icon),

                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.28),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.35),
                          ],
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 14,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.48),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        event.category,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    bottom: 14,
                    left: 15,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          dateText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(17, 16, 17, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.3,
                    ),
                  ),

                  if (event.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      event.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],

                  const SizedBox(height: 15),

                  Row(
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          timeText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: Color(0xFF0D9488),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          event.venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  Divider(height: 1, color: theme.colorScheme.outlineVariant),

                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Explore event',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 17,
                        color: theme.colorScheme.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder(Color color, IconData icon) {
    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.13),
      child: Center(child: Icon(icon, color: color, size: 65)),
    );
  }
}

// ============================================================
// EVENT EMPTY / ERROR MESSAGE
// ============================================================

class _EventMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final String buttonText;
  final VoidCallback onPressed;

  const _EventMessage({
    required this.icon,
    required this.message,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: onPressed, child: Text(buttonText)),
        ],
      ),
    );
  }
}

// ============================================================
// QUICK ACTION CARD
// ============================================================

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 145),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 23),
              ),
              const SizedBox(height: 15),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}