import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../services/user_profile_service.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  final UserProfileService _profileService = UserProfileService.instance;

  bool _isLoading = true;
  bool _isPrivate = false;
  bool _isUpdatingPrivacy = false;

  List<Map<String, dynamic>> _requests = [];
  final Map<String, String> _requestNames = {};
  final Map<String, String> _requestUsernames = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        throw Exception('Please sign in again.');
      }

      final evgId = await _profileService.getEvgId(user.id);
      final privacy = await _profileService.isPrivateProfile(evgId);
      final requests = await _profileService.getPendingFollowRequests();

      final followerIds = requests
          .map((request) => request['follower_id'] as String)
          .toList();

      if (followerIds.isNotEmpty) {
        await _profileService.loadProfiles(followerIds);

        for (final id in followerIds) {
          final profile = await _profileService.getProfileByEvgId(id);

          if (profile != null) {
            _requestNames[id] = profile.name;
            _requestUsernames[id] = profile.username;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _isPrivate = privacy;
        _requests = requests;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);
      _showMessage(_errorMessage(e));
    }
  }

  Future<void> _updatePrivacy(bool value) async {
    setState(() => _isUpdatingPrivacy = true);

    try {
      await _profileService.updatePrivacy(value);

      if (!mounted) return;

      setState(() {
        _isPrivate = value;
        _isUpdatingPrivacy = false;
      });

      _showMessage(
        value ? 'Your account is now private.' : 'Your account is now public.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isUpdatingPrivacy = false);
      _showMessage(_errorMessage(e));
    }
  }

  Future<void> _respondToRequest(String followerId, bool accept) async {
    try {
      await _profileService.respondToFollowRequest(
        followerEvgId: followerId,
        accept: accept,
      );

      if (!mounted) return;

      setState(() {
        _requests.removeWhere(
          (request) => request['follower_id'] == followerId,
        );
      });

      _showMessage(
        accept ? 'Follow request accepted.' : 'Follow request rejected.',
      );
    } catch (e) {
      _showMessage(_errorMessage(e));
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    bool obscurePassword = true;
    bool obscureConfirm = true;
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change Password'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'New password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setDialogState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Enter a new password.';
                        }
                        if (value.length < 6) {
                          return 'Password must be at least 6 characters.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: confirmController,
                      obscureText: obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Confirm new password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setDialogState(() {
                              obscureConfirm = !obscureConfirm;
                            });
                          },
                          icon: Icon(
                            obscureConfirm
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value != passwordController.text) {
                          return 'Passwords do not match.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          setDialogState(() => isSaving = true);

                          try {
                            await Supabase.instance.client.auth.updateUser(
                              UserAttributes(password: passwordController.text),
                            );

                            if (!dialogContext.mounted) return;

                            Navigator.pop(dialogContext);

                            if (mounted) {
                              _showMessage('Password updated successfully.');
                            }
                          } catch (e) {
                            setDialogState(() => isSaving = false);

                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(content: Text(_errorMessage(e))),
                              );
                            }
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Update Password'),
                ),
              ],
            );
          },
        );
      },
    );

    passwordController.dispose();
    confirmController.dispose();
  }

  String _errorMessage(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Security')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _sectionTitle('Account Privacy'),
                  Card(
                    child: SwitchListTile(
                      value: _isPrivate,
                      onChanged: _isUpdatingPrivacy ? null : _updatePrivacy,
                      secondary: const Icon(Icons.lock_outline),
                      title: const Text('Private Account'),
                      subtitle: const Text(
                        'When enabled, people must send a follow request '
                        'before they can follow you.',
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  _sectionTitle('Follow Requests'),
                  if (_requests.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.person_add_alt_1,
                              size: 36,
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No pending follow requests',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._requests.map((request) {
                      final followerId = request['follower_id'] as String;

                      final name = _requestNames[followerId] ?? followerId;

                      final username = _requestUsernames[followerId] ?? '';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    child: Text(
                                      name.isNotEmpty
                                          ? name[0].toUpperCase()
                                          : '?',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          username.isNotEmpty
                                              ? '@$username'
                                              : followerId,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          _respondToRequest(followerId, false),
                                      child: const Text('Reject'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () =>
                                          _respondToRequest(followerId, true),
                                      child: const Text('Accept'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: 24),

                  _sectionTitle('Password & Security'),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.password),
                      title: const Text('Change Password'),
                      subtitle: const Text('Update your account password.'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showChangePasswordDialog,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Card(
                    child: const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('Your account security'),
                      subtitle: Text(
                        'Keep your password private and use a strong '
                        'password to protect your Event.Go account.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary),
      ),
    );
  }
}
