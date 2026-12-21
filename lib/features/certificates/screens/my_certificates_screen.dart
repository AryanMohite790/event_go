import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/certificate_model.dart';
import '../services/certificate_service.dart';
import 'certificate_preview_screen.dart';

enum _CertificateFilter { all, issued, revoked }

class MyCertificatesScreen extends StatefulWidget {
  final String userId;

  const MyCertificatesScreen({super.key, required this.userId});

  @override
  State<MyCertificatesScreen> createState() => _MyCertificatesScreenState();
}

class _MyCertificatesScreenState extends State<MyCertificatesScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  List<CertificateModel> _certificates = [];

  final TextEditingController _searchController = TextEditingController();

  _CertificateFilter _filter = _CertificateFilter.all;

  @override
  void initState() {
    super.initState();
    _loadCertificates();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCertificates() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final certificates = await CertificateService.instance.getMyCertificates(
        widget.userId,
      );

      if (!mounted) return;

      setState(() {
        _certificates = certificates;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('MY CERTIFICATES ERROR: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() {
        _errorMessage = 'Unable to load certificates. Please try again.';
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();
    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');

    return '$day/$month/${localDate.year}';
  }

  List<CertificateModel> get _filteredCertificates {
    final query = _searchController.text.trim().toLowerCase();

    return _certificates.where((certificate) {
      final matchesFilter = switch (_filter) {
        _CertificateFilter.all => true,
        _CertificateFilter.issued => certificate.isIssued,
        _CertificateFilter.revoked => !certificate.isIssued,
      };

      final matchesSearch =
          query.isEmpty ||
          certificate.eventTitle.toLowerCase().contains(query) ||
          certificate.attendeeName.toLowerCase().contains(query) ||
          certificate.certificateNumber.toLowerCase().contains(query) ||
          certificate.certificateType.toLowerCase().contains(query);

      return matchesFilter && matchesSearch;
    }).toList()..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  }

  void _openCertificate(CertificateModel certificate) {
    if (!certificate.isIssued) {
      _showCertificateDetails(certificate);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CertificatePreviewScreen(certificate: certificate),
      ),
    );
  }

  void _showCertificateDetails(CertificateModel certificate) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Certificate Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                certificate.eventTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              _detailRow('Participant', certificate.attendeeName),
              _detailRow('Certificate ID', certificate.certificateNumber),
              _detailRow('Event date', _formatDate(certificate.eventStartDate)),
              _detailRow('Venue', certificate.eventVenue),
              _detailRow('Issued on', _formatDate(certificate.issuedAt)),
              _detailRow('Type', certificate.certificateType),
              _detailRow('Status', certificate.isIssued ? 'Issued' : 'Revoked'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          if (certificate.isIssued)
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _openCertificate(certificate);
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Open PDF'),
            ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(
            value.isEmpty ? 'Not available' : value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistics(ColorScheme colors) {
    final issued = _certificates
        .where((certificate) => certificate.isIssued)
        .length;

    final revoked = _certificates.length - issued;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.workspace_premium_outlined,
                size: 35,
                color: AppColors.primary,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your achievements',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_certificates.length} certificate records',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _statItem('Issued', issued.toString(), Colors.green),
              ),
              Expanded(
                child: _statItem('Revoked', revoked.toString(), Colors.red),
              ),
              Expanded(
                child: _statItem(
                  'Total',
                  _certificates.length.toString(),
                  AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Search event, attendee or certificate ID',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close),
                tooltip: 'Clear search',
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _buildFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip('All', _CertificateFilter.all),
          const SizedBox(width: 8),
          _filterChip('Issued', _CertificateFilter.issued),
          const SizedBox(width: 8),
          _filterChip('Revoked', _CertificateFilter.revoked),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _CertificateFilter filter) {
    final selected = _filter == filter;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primary.withValues(alpha: 0.15),
      onSelected: (_) {
        setState(() => _filter = filter);
      },
      labelStyle: TextStyle(
        color: selected
            ? AppColors.primary
            : Theme.of(context).colorScheme.onSurface,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      side: BorderSide(
        color: selected
            ? AppColors.primary
            : Theme.of(context).colorScheme.outlineVariant,
      ),
    );
  }

  Widget _buildCertificateCard(
    CertificateModel certificate,
    ColorScheme colors,
  ) {
    final isIssued = certificate.isIssued;

    return Card(
      margin: const EdgeInsets.only(bottom: 13),
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openCertificate(certificate),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                height: 52,
                width: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.workspace_premium_outlined,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      certificate.eventTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Issued ${_formatDate(certificate.issuedAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      certificate.certificateNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isIssued
                            ? Colors.green.withValues(alpha: 0.10)
                            : Colors.red.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isIssued ? 'ISSUED' : 'REVOKED',
                        style: TextStyle(
                          color: isIssued ? Colors.green : Colors.red,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _showCertificateDetails(certificate),
                tooltip: 'Certificate details',
                icon: Icon(Icons.info_outline, color: colors.onSurfaceVariant),
              ),
              Icon(
                isIssued ? Icons.picture_as_pdf_outlined : Icons.block_outlined,
                color: isIssued ? AppColors.primary : Colors.red,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoResults() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 58,
            color: Theme.of(context).colorScheme.onSurfaceVariant
                .withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          const Text(
            'No matching certificates',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Try another search or change the filter.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.workspace_premium_outlined,
              size: 72,
              color: colors.onSurfaceVariant.withValues(alpha: 0.65),
            ),
            const SizedBox(height: 17),
            const Text(
              'No certificates yet',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Certificates issued to you by event organizers will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _loadCertificates,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 58,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 14),
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadCertificates,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filteredCertificates = _filteredCertificates;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Certificates',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadCertificates,
            tooltip: 'Refresh history',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _buildErrorState()
          : _certificates.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
              onRefresh: _loadCertificates,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  _buildStatistics(colors),
                  const SizedBox(height: 20),
                  Text(
                    'Certificate History',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildSearchField(),
                  const SizedBox(height: 12),
                  _buildFilters(),
                  const SizedBox(height: 14),
                  if (filteredCertificates.isEmpty)
                    _buildNoResults()
                  else ...[
                    Text(
                      '${filteredCertificates.length} certificate(s) found',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final certificate in filteredCertificates)
                      _buildCertificateCard(certificate, colors),
                  ],
                ],
              ),
            ),
    );
  }
}
