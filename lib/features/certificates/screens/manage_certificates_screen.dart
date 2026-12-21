import 'package:flutter/material.dart';

import '../../registration/services/registration_service.dart';
import '../../registration/models/registration_model.dart';
import '../models/certificate_model.dart';
import '../models/certificate_template_model.dart';
import '../services/certificate_service.dart';
import '../services/certificate_template_service.dart';
import 'certificate_templates_screen.dart';

class ManageCertificatesScreen extends StatefulWidget {
  final String eventId;
  final String eventTitle;

  const ManageCertificatesScreen({
    super.key,
    required this.eventId,
    required this.eventTitle,
  });

  @override
  State<ManageCertificatesScreen> createState() =>
      _ManageCertificatesScreenState();
}

class _ManageCertificatesScreenState extends State<ManageCertificatesScreen> {
  bool _isLoading = true;
  bool _isIssuing = false;
  String? _revokingCertificateNumber;

  int _progressCurrent = 0;
  int _progressTotal = 0;

  String _selectedTemplate = 'classic';

  List<RegistrationModel> _participants = [];
  List<CertificateModel> _certificates = [];
  List<CertificateTemplateModel> _customTemplates = [];

  final Set<String> _selectedRegistrationIds = {};

  bool get _isCustomSelected => _selectedTemplate.startsWith('custom:');

  String? get _selectedCustomTemplateId {
    if (!_isCustomSelected) return null;
    return _selectedTemplate.substring('custom:'.length);
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final registrations = await RegistrationService.instance
          .getRegistrationsByEvent(widget.eventId);

      final certificates = await CertificateService.instance
          .getCertificatesByEvent(widget.eventId);

      final templates = await CertificateTemplateService.instance
          .getTemplatesByEvent(widget.eventId);

      if (!mounted) return;

      final activeTemplates = templates
          .where((template) => template.isActive)
          .toList();

      setState(() {
        _participants = registrations
            .where(
              (registration) =>
                  registration.status == RegistrationStatus.checkedIn,
            )
            .toList();

        _certificates = certificates;
        _customTemplates = activeTemplates;

        if (_isCustomSelected &&
            !_customTemplates.any(
              (template) => template.templateId == _selectedCustomTemplateId,
            )) {
          _selectedTemplate = 'classic';
        }

        _selectedRegistrationIds.clear();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load certificates: $e')),
      );
    }
  }

  CertificateModel? _certificateFor(String registrationId) {
    for (final certificate in _certificates) {
      if (certificate.registrationId == registrationId) {
        return certificate;
      }
    }
    return null;
  }

  void _toggleSelection(String registrationId, bool selected) {
    setState(() {
      if (selected) {
        _selectedRegistrationIds.add(registrationId);
      } else {
        _selectedRegistrationIds.remove(registrationId);
      }
    });
  }

  Future<void> _openCustomTemplates() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CertificateTemplatesScreen(
          eventId: widget.eventId,
          eventTitle: widget.eventTitle,
        ),
      ),
    );

    if (mounted) {
      await _loadData();
    }
  }

  Future<void> _issueSelectedCertificates() async {
    if (_selectedRegistrationIds.isEmpty || _isIssuing) return;

    if (_isCustomSelected &&
        !_customTemplates.any(
          (template) => template.templateId == _selectedCustomTemplateId,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an available custom template.'),
        ),
      );
      return;
    }

    final selectedIds = _selectedRegistrationIds.toList();

    setState(() {
      _isIssuing = true;
      _progressCurrent = 0;
      _progressTotal = selectedIds.length;
    });

    int issuedCount = 0;
    int failedCount = 0;
    int skippedCount = 0;

    for (final registrationId in selectedIds) {
      final existing = _certificateFor(registrationId);

      if (existing != null && existing.isIssued) {
        skippedCount++;

        if (mounted) {
          setState(() => _progressCurrent++);
        }
        continue;
      }

      try {
        final certificate = await CertificateService.instance
            .issueParticipationCertificate(
              registrationId: registrationId,
              templateKey: _isCustomSelected ? 'custom' : _selectedTemplate,
              customTemplateId: _selectedCustomTemplateId,
            );

        if (certificate.isIssued) {
          issuedCount++;
        } else {
          failedCount++;
        }
      } catch (_) {
        failedCount++;
      }

      if (mounted) {
        setState(() => _progressCurrent++);
      }
    }

    if (!mounted) return;

    setState(() {
      _isIssuing = false;
      _selectedRegistrationIds.clear();
    });

    await _loadData();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          'Issued: $issuedCount'
          ' | Failed: $failedCount'
          ' | Skipped: $skippedCount',
        ),
      ),
    );
  }

  Future<void> _revokeCertificate(CertificateModel certificate) async {
    if (_isIssuing || _revokingCertificateNumber != null) return;

    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Revoke Certificate?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will mark the certificate as revoked. '
              'Its QR verification will show that it is no longer valid.',
            ),
            const SizedBox(height: 16),
            Text(
              'Certificate: ${certificate.certificateNumber}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'Enter the reason for revocation',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Revoke Certificate'),
          ),
        ],
      ),
    );

    final reason = reasonController.text.trim();
    reasonController.dispose();

    if (confirmed != true || !mounted) return;

    setState(() {
      _revokingCertificateNumber = certificate.certificateNumber;
    });

    try {
      await CertificateService.instance.revokeCertificate(
        certificateNumber: certificate.certificateNumber,
        reason: reason.isEmpty ? null : reason,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Certificate revoked successfully.')),
      );

      await _loadData();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not revoke certificate: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _revokingCertificateNumber = null);
      }
    }
  }

  Widget _buildProgressCard() {
    if (!_isIssuing) return const SizedBox.shrink();

    final progress = _progressTotal == 0
        ? 0.0
        : _progressCurrent / _progressTotal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Issuing certificates...',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 8),
            Text(
              '$_progressCurrent of $_progressTotal processed',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTemplateSelector() {
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: 'classic', child: Text('Classic')),
      const DropdownMenuItem(value: 'modern', child: Text('Modern')),
      const DropdownMenuItem(value: 'elegant', child: Text('Elegant')),
      ..._customTemplates.map(
        (template) => DropdownMenuItem(
          value: 'custom:${template.templateId}',
          child: Text(
            'Custom: ${template.templateName}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];

    return DropdownButtonFormField<String>(
      initialValue: _selectedTemplate,
      isExpanded: true,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        prefixIcon: Icon(Icons.workspace_premium_outlined),
      ),
      items: items,
      onChanged: _isIssuing
          ? null
          : (value) {
              if (value != null) {
                setState(() => _selectedTemplate = value);
              }
            },
    );
  }

  Widget _buildTemplateManagementCard() {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.design_services_outlined),
        ),
        title: const Text(
          'Custom Certificate Templates',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${_customTemplates.length} active custom template(s)'),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: _isIssuing ? null : _openCustomTemplates,
      ),
    );
  }

  Widget _buildParticipants() {
    if (_participants.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Text(
            'No checked-in participants found yet.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: _participants.map((participant) {
        final certificate = _certificateFor(participant.registrationId);

        final alreadyIssued = certificate != null && certificate.isIssued;
        final hasExistingCertificate = certificate != null;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: CheckboxListTile(
            value: _selectedRegistrationIds.contains(
              participant.registrationId,
            ),
            onChanged: hasExistingCertificate || _isIssuing
                ? null
                : (value) => _toggleSelection(
                    participant.registrationId,
                    value ?? false,
                  ),
            title: Text(
              participant.attendeeName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              alreadyIssued
                  ? 'Certificate already issued'
                  : hasExistingCertificate
                  ? 'Certificate exists: ${certificate.status}'
                  : participant.attendeeEmail,
            ),
            secondary: Icon(
              alreadyIssued
                  ? Icons.verified
                  : hasExistingCertificate
                  ? Icons.info_outline
                  : Icons.person_outline,
              color: alreadyIssued
                  ? Colors.green
                  : hasExistingCertificate
                  ? Colors.orange
                  : null,
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildIssuedCertificates() {
    if (_certificates.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text('No certificates have been issued yet.')),
      );
    }

    final sortedCertificates = [..._certificates]
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));

    return Column(
      children: sortedCertificates.map((certificate) {
        final isIssued = certificate.isIssued;
        final isRevoking =
            _revokingCertificateNumber == certificate.certificateNumber;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isIssued
                  ? Colors.green.withValues(alpha: 0.12)
                  : Colors.red.withValues(alpha: 0.12),
              child: Icon(
                isIssued ? Icons.verified : Icons.block,
                color: isIssued ? Colors.green : Colors.red,
              ),
            ),
            title: Text(
              certificate.attendeeName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text('No: ${certificate.certificateNumber}'),
                Text(
                  isIssued ? 'Status: Issued' : 'Status: Revoked',
                  style: TextStyle(
                    color: isIssued ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            isThreeLine: true,
            trailing: isIssued
                ? TextButton(
                    onPressed: _isIssuing || _revokingCertificateNumber != null
                        ? null
                        : () => _revokeCertificate(certificate),
                    child: isRevoking
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Revoke',
                            style: TextStyle(color: Colors.red),
                          ),
                  )
                : const Icon(Icons.lock_outline, color: Colors.red),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final issuedCount = _certificates
        .where((certificate) => certificate.isIssued)
        .length;

    final revokedCount = _certificates.length - issuedCount;

    final availableParticipants = _participants
        .where(
          (participant) => _certificateFor(participant.registrationId) == null,
        )
        .toList();

    final allAvailableSelected =
        availableParticipants.isNotEmpty &&
        availableParticipants.every(
          (participant) =>
              _selectedRegistrationIds.contains(participant.registrationId),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Certificates'),
        actions: [
          IconButton(
            onPressed: _isLoading || _isIssuing ? null : _loadData,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _isIssuing ? () async {} : _loadData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.eventTitle,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _StatItem(
                                  label: 'Eligible',
                                  value: _participants.length.toString(),
                                ),
                              ),
                              Expanded(
                                child: _StatItem(
                                  label: 'Issued',
                                  value: issuedCount.toString(),
                                ),
                              ),
                              Expanded(
                                child: _StatItem(
                                  label: 'Revoked',
                                  value: revokedCount.toString(),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildProgressCard(),
                  const SizedBox(height: 16),
                  Text(
                    'Template Designer',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildTemplateManagementCard(),
                  const SizedBox(height: 20),
                  Text(
                    'Choose Certificate Design',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildTemplateSelector(),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Checked-in Participants',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: availableParticipants.isEmpty || _isIssuing
                            ? null
                            : () {
                                setState(() {
                                  if (allAvailableSelected) {
                                    _selectedRegistrationIds.clear();
                                  } else {
                                    _selectedRegistrationIds
                                      ..clear()
                                      ..addAll(
                                        availableParticipants.map(
                                          (participant) =>
                                              participant.registrationId,
                                        ),
                                      );
                                  }
                                });
                              },
                        child: Text(
                          allAvailableSelected ? 'Deselect all' : 'Select all',
                        ),
                      ),
                    ],
                  ),
                  _buildParticipants(),
                  const SizedBox(height: 24),
                  Text(
                    'Issued Certificates',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildIssuedCertificates(),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _selectedRegistrationIds.isEmpty || _isIssuing
                          ? null
                          : _issueSelectedCertificates,
                      icon: _isIssuing
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.workspace_premium),
                      label: Text(
                        _isIssuing
                            ? 'Issuing certificates...'
                            : 'Issue Certificates '
                                  '(${_selectedRegistrationIds.length})',
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;

  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
