import 'package:material_ui/material_ui.dart';

import '../models/community_model.dart';
import '../services/community_service.dart';
import '../services/event_service.dart';

class CreateEventScreen extends StatefulWidget {
  final String currentUserId;

  const CreateEventScreen({
    super.key,
    required this.currentUserId,
  });

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _venueController = TextEditingController();
  final _capacityController = TextEditingController();

  List<CommunityModel> _communities = [];
  String? _selectedCommunityId;
  String _category = 'Education';

  DateTime? _startDate;
  DateTime? _endDate;

  bool _loading = false;
  bool _loadingCommunities = true;
  String? _communityError;

  final List<String> _categories = [
    'Education',
    'Technology',
    'Sports',
    'Entertainment',
    'Business',
    'Social',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  Future<void> _loadCommunities() async {
    setState(() {
      _loadingCommunities = true;
      _communityError = null;
    });

    try {
      final communities =
          await CommunityService.instance.getCommunitiesByCreator(
        widget.currentUserId,
      );

      if (!mounted) return;

      setState(() {
        _communities = communities;
        _selectedCommunityId =
            communities.isNotEmpty ? communities.first.communityId : null;
        _loadingCommunities = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadingCommunities = false;
        _communityError = 'Unable to load your communities. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _venueController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(bool isStart) async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate:
          isStart ? (_startDate ?? now) : (_endDate ?? _startDate ?? now),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = selected;
        if (_endDate != null && _endDate!.isBefore(selected)) {
          _endDate = null;
        }
      } else {
        _endDate = selected;
      }
    });
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Select date';

    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCommunityId == null ||
        _startDate == null ||
        _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a community and both dates.'),
        ),
      );
      return;
    }

    if (_endDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date cannot be before start date.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final event = await EventService.instance.createEvent(
        communityId: _selectedCommunityId!,
        hostUserId: widget.currentUserId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        venue: _venueController.text.trim(),
        startDate: _startDate!,
        endDate: _endDate!,
        capacity: int.parse(_capacityController.text.trim()),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event created as draft successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, event);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Event'),
      ),
      body: _loadingCommunities
          ? const Center(child: CircularProgressIndicator())
          : _communityError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _communityError!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 15),
                        ElevatedButton(
                          onPressed: _loadCommunities,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _communities.isEmpty
                  ? const Center(
                      child: Text(
                        'Create a community first to create an event.',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Event Information',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 22),
                            _label('Event Title'),
                            TextFormField(
                              controller: _titleController,
                              decoration: _decoration(
                                'Enter event title',
                                Icons.event,
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                      ? 'Event title is required'
                                      : null,
                            ),
                            const SizedBox(height: 18),
                            _label('Description'),
                            TextFormField(
                              controller: _descriptionController,
                              maxLines: 3,
                              decoration: _decoration(
                                'Describe your event',
                                Icons.description_outlined,
                              ),
                            ),
                            const SizedBox(height: 18),
                            _label('Community'),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedCommunityId,
                              decoration: _decoration(
                                'Select community',
                                Icons.groups_outlined,
                              ),
                              items: _communities.map((community) {
                                return DropdownMenuItem(
                                  value: community.communityId,
                                  child: Text(community.name),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedCommunityId = value;
                                });
                              },
                            ),
                            const SizedBox(height: 18),
                            _label('Category'),
                            DropdownButtonFormField<String>(
                              initialValue: _category,
                              decoration: _decoration(
                                'Select category',
                                Icons.category_outlined,
                              ),
                              items: _categories.map((category) {
                                return DropdownMenuItem(
                                  value: category,
                                  child: Text(category),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _category = value);
                                }
                              },
                            ),
                            const SizedBox(height: 18),
                            _label('Venue'),
                            TextFormField(
                              controller: _venueController,
                              decoration: _decoration(
                                'Enter event venue',
                                Icons.location_on_outlined,
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                      ? 'Venue is required'
                                      : null,
                            ),
                            const SizedBox(height: 18),
                            _label('Capacity'),
                            TextFormField(
                              controller: _capacityController,
                              keyboardType: TextInputType.number,
                              decoration: _decoration(
                                'Maximum attendees',
                                Icons.people_outline,
                              ),
                              validator: (value) {
                                final capacity = int.tryParse(value ?? '');
                                if (capacity == null || capacity <= 0) {
                                  return 'Enter a valid capacity';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 22),
                            _label('Start Date'),
                            _dateButton(
                              _formatDate(_startDate),
                              () => _selectDate(true),
                            ),
                            const SizedBox(height: 16),
                            _label('End Date'),
                            _dateButton(
                              _formatDate(_endDate),
                              () => _selectDate(false),
                            ),
                            const SizedBox(height: 30),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: ElevatedButton(
                                onPressed: _loading ? null : _createEvent,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4F46E5),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                child: _loading
                                    ? const CircularProgressIndicator(
                                        color: Colors.white,
                                      )
                                    : const Text(
                                        'Create Event',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _dateButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.calendar_month),
        label: Text(text),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.all(16),
          alignment: Alignment.centerLeft,
        ),
      ),
    );
  }

  InputDecoration _decoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF6366F1)),
      filled: true,
      fillColor: const Color(0xFFF1F5F9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }
}
