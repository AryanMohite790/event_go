import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../models/staff_permissions.dart';
import '../services/role_management_service.dart';

class StaffPermissionsScreen extends StatefulWidget {
  final String eventId;
  final String staffUserId;

  const StaffPermissionsScreen({
    super.key,
    required this.eventId,
    required this.staffUserId,
  });

  @override
  State<StaffPermissionsScreen> createState() => _StaffPermissionsScreenState();
}

class _StaffPermissionsScreenState extends State<StaffPermissionsScreen> {
  final RoleManagementService _service = RoleManagementService.instance;

  bool _isLoading = true;
  bool _isSaving = false;

  bool manageRegistrations = false;
  bool scanTickets = false;
  bool sendNotifications = false;
  bool editEventDetails = false;
  bool viewAnalytics = false;
  bool manageOtherStaff = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    try {
      final permissions = await _service.getPermissions(
        eventId: widget.eventId,
        userId: widget.staffUserId,
      );

      if (!mounted) return;

      final savedPermissions = permissions ?? const StaffPermissions();

      setState(() {
        manageRegistrations = savedPermissions.manageRegistrations;
        scanTickets = savedPermissions.scanTickets;
        sendNotifications = savedPermissions.sendNotifications;
        editEventDetails = savedPermissions.editEventDetails;
        viewAnalytics = savedPermissions.viewAnalytics;
        manageOtherStaff = savedPermissions.manageOtherStaff;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  int get _enabledCount {
    return [
      manageRegistrations,
      scanTickets,
      sendNotifications,
      editEventDetails,
      viewAnalytics,
      manageOtherStaff,
    ].where((value) => value).length;
  }

  Future<void> _savePermissions() async {
    if (_isSaving || _isLoading) return;

    setState(() => _isSaving = true);

    try {
      await _service.assignPermissions(
        eventId: widget.eventId,
        userId: widget.staffUserId,
        permissions: StaffPermissions(
          manageRegistrations: manageRegistrations,
          scanTickets: scanTickets,
          sendNotifications: sendNotifications,
          editEventDetails: editEventDetails,
          viewAnalytics: viewAnalytics,
          manageOtherStaff: manageOtherStaff,
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Staff permissions saved successfully!'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionTile({
    required String title,
    required String description,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final color = value
        ? AppColors.primary
        : Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 8,
        ),
        child: Row(
          children: [
            Container(
              height: 43,
              width: 43,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color: color,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              activeTrackColor: AppColors.primary,
              onChanged: _isLoading || _isSaving ? null : onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF4F46E5),
            Color(0xFF7C3AED),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 49,
                width: 49,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Access Control',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Customize staff permissions',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            widget.staffUserId,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Event ID: ${widget.eventId}',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 19),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Enabled permissions',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              ),
              Text(
                '$_enabledCount / 6',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: _enabledCount / 6,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveSection() {
    return Container(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton.icon(
          onPressed: _isLoading || _isSaving ? null : _savePermissions,
          icon: _isSaving
              ? const SizedBox(
                  height: 19,
                  width: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_rounded),
          label: Text(
            _isSaving ? 'Saving...' : 'Save Permissions',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Permissions'),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      10,
                    ),
                    children: [
                      _header(),
                      _sectionTitle(
                        'Event Operations',
                        'Control daily event activities.',
                      ),
                      _permissionTile(
                        title: 'Manage Registrations',
                        description: 'View and manage event registrations.',
                        icon: Icons.people_alt_outlined,
                        value: manageRegistrations,
                        onChanged: (v) => setState(
                          () => manageRegistrations = v,
                        ),
                      ),
                      _permissionTile(
                        title: 'Scan Tickets',
                        description: 'Scan attendee QR tickets.',
                        icon: Icons.qr_code_scanner_rounded,
                        value: scanTickets,
                        onChanged: (v) => setState(
                          () => scanTickets = v,
                        ),
                      ),
                      _sectionTitle(
                        'Communication',
                        'Control event updates and information.',
                      ),
                      _permissionTile(
                        title: 'Send Notifications',
                        description: 'Send updates to event attendees.',
                        icon: Icons.notifications_active_outlined,
                        value: sendNotifications,
                        onChanged: (v) => setState(
                          () => sendNotifications = v,
                        ),
                      ),
                      _permissionTile(
                        title: 'Edit Event Details',
                        description: 'Change event information.',
                        icon: Icons.edit_calendar_outlined,
                        value: editEventDetails,
                        onChanged: (v) => setState(
                          () => editEventDetails = v,
                        ),
                      ),
                      _sectionTitle(
                        'Management & Reports',
                        'Control advanced staff access.',
                      ),
                      _permissionTile(
                        title: 'View Analytics',
                        description: 'Access event reports and statistics.',
                        icon: Icons.analytics_outlined,
                        value: viewAnalytics,
                        onChanged: (v) => setState(
                          () => viewAnalytics = v,
                        ),
                      ),
                      _permissionTile(
                        title: 'Manage Other Staff',
                        description: 'Manage staff members and their access.',
                        icon: Icons.manage_accounts_outlined,
                        value: manageOtherStaff,
                        onChanged: (v) => setState(
                          () => manageOtherStaff = v,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                  ),
                  child: _saveSection(),
                ),
              ],
            ),
    );
  }
}
