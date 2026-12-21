import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  static const String supportEmail = 'eventgo0rganisation@gmail.com';

  Future<void> _sendEmail({required String subject, String body = ''}) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      queryParameters: {'subject': subject, if (body.isNotEmpty) 'body': body},
    );

    try {
      final launched = await launchUrl(
        emailUri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw Exception('Could not open email application.');
      }
    } catch (_) {
      // The screen will show an error if no email app is available.
      rethrow;
    }
  }

  void _showEmailError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open your email app. Please try again.'),
      ),
    );
  }

  void _contactSupport(BuildContext context) async {
    try {
      await _sendEmail(subject: 'Event.Go Support Request');
    } catch (_) {
      if (context.mounted) _showEmailError(context);
    }
  }

  void _reportProblem(BuildContext context) async {
    try {
      await _sendEmail(
        subject: 'Event.Go - Report a Problem',
        body:
            'Hello Event.Go Support Team,\n\n'
            'I am facing the following problem:\n\n\n'
            'Device details (optional):\n\n'
            'Thank you.',
      );
    } catch (_) {
      if (context.mounted) _showEmailError(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onSurface;
    final secondaryColor = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Help & Support',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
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
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.support_agent_rounded,
                  color: Colors.white,
                  size: 42,
                ),
                SizedBox(height: 16),
                Text(
                  'How can we help you?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'We are here to help you with your Event.Go experience.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          Text(
            'Frequently Asked Questions',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          _faq(
            context,
            question: 'What is Event.Go?',
            answer:
                'Event.Go is a platform where users and organisations '
                'can create events, manage registrations, invite staff '
                'and manage event attendance.',
          ),
          _faq(
            context,
            question: 'How can I create an event?',
            answer:
                'Log in to your account, open the Events section and '
                'use the Create Event option to add your event details.',
          ),
          _faq(
            context,
            question: 'What is my EVG ID?',
            answer:
                'Your EVG ID is your unique Event.Go account identity. '
                'You can find it on your Profile screen.',
          ),
          _faq(
            context,
            question: 'How can I join an event?',
            answer:
                'Find an event in Event.Go, open its details and follow '
                'the available registration instructions.',
          ),
          _faq(
            context,
            question: 'How do staff invitations work?',
            answer:
                'An event host can invite users to help manage an event. '
                'Invited users can review and respond to their invitations.',
          ),
          _faq(
            context,
            question: 'How can I reset my password?',
            answer:
                'Use the Forgot Password option on the login screen '
                'to begin the password recovery process.',
          ),

          const SizedBox(height: 28),

          Text(
            'Contact Us',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          _actionTile(
            context,
            icon: Icons.email_outlined,
            title: 'Contact Support',
            subtitle: supportEmail,
            onTap: () => _contactSupport(context),
          ),
          _actionTile(
            context,
            icon: Icons.bug_report_outlined,
            title: 'Report a Problem',
            subtitle: 'Tell us about an issue in the app',
            onTap: () => _reportProblem(context),
          ),

          const SizedBox(height: 28),

          Text(
            'About',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      Icons.event_available_rounded,
                      color: AppColors.primary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Event.Go',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your events, organised in one place.',
                          style: TextStyle(color: secondaryColor, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          Center(
            child: Text(
              'Need more help? Contact our support team.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: secondaryColor),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _faq(
    BuildContext context, {
    required String question,
    required String answer,
  }) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 9),
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          question,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            answer,
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: theme.colorScheme.surfaceContainerLow,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: Icon(icon, color: AppColors.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
      ),
    );
  }
}
