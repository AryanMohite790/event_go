import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/community_model.dart';
import '../models/event_model.dart';
import '../services/community_service.dart';
import '../services/event_service.dart';
import '../services/event_image_service.dart';
import 'venue_map_picker_screen.dart';

class CreateEventScreen extends StatefulWidget {
  final String currentUserId;

  const CreateEventScreen({super.key, required this.currentUserId});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _venueController = TextEditingController();
  final _capacityController = TextEditingController();

  final ImagePicker _imagePicker = ImagePicker();

  XFile? _selectedImage;

  List<CommunityModel> _communities = [];
  String? _selectedCommunityId;

  String _category = 'Education';
  EventVisibility _visibility = EventVisibility.public;

  DateTime? _startDate;
  DateTime? _endDate;

  double? _latitude;
  double? _longitude;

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
      final communities = await CommunityService.instance
          .getCommunitiesByCreator(widget.currentUserId);

      if (!mounted) return;

      setState(() {
        _communities = communities;
        _selectedCommunityId = null;
        _loadingCommunities = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _communities = [];
        _selectedCommunityId = null;
        _loadingCommunities = false;
        _communityError = 'Unable to load communities. You can still create an independent event.';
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

  // SELECT EVENT COVER IMAGE
  Future<void> _pickEventImage() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
      );

      if (image == null || !mounted) return;

      final file = File(image.path);
      final size = await file.length();

      if (size > 5 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image must be smaller than 5 MB.')),
        );
        return;
      }

      setState(() {
        _selectedImage = image;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to select image: $e')));
    }
  }

  void _removeEventImage() {
    setState(() {
      _selectedImage = null;
    });
  }

  Future<void> _selectVenueOnMap() async {
    final result = await Navigator.push<Map<String, double>>(
      context,
      MaterialPageRoute(
        builder: (_) => VenueMapPickerScreen(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _latitude = result['latitude'];
      _longitude = result['longitude'];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Venue location selected successfully.')),
    );
  }

  void _clearMapLocation() {
    setState(() {
      _latitude = null;
      _longitude = null;
    });
  }

  Future<void> _selectDate(bool isStart) async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: isStart
          ? (_startDate ?? now)
          : (_endDate ?? _startDate ?? now),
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

  // CREATE EVENT AND UPLOAD COVER IMAGE
  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;

    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select both event dates.')),
      );
      return;
    }

    if (_visibility == EventVisibility.community && _selectedCommunityId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a community for a community-only event.'),
        ),
      );
      return;
    }

    if (_endDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date cannot be before start date.')),
      );
      return;
    }

    setState(() => _loading = true);

    EventModel? createdEvent;

    try {
      // First create the event draft.
      createdEvent = await EventService.instance.createEvent(
        communityId: _selectedCommunityId,
        hostUserId: widget.currentUserId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        venue: _venueController.text.trim(),
        startDate: _startDate!,
        endDate: _endDate!,
        capacity: int.parse(_capacityController.text.trim()),
        visibility: _visibility,
        latitude: _latitude,
        longitude: _longitude,
      );

      // Upload image if the host selected one.
      if (_selectedImage != null) {
        final imageUrl = await EventImageService().uploadEventImage(
          image: _selectedImage!,
          eventId: createdEvent.eventId,
        );

        final updatedEvent = createdEvent.copyWith(imageUrl: imageUrl);

        final saved = await EventService.instance.updateEvent(
          eventId: createdEvent.eventId,
          hostUserId: widget.currentUserId,
          updatedEvent: updatedEvent,
        );

        if (!saved) {
          throw Exception(
            'Image uploaded, but its URL could not be saved to the event.',
          );
        }

        createdEvent = updatedEvent;
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event created successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, createdEvent);
    } catch (e) {
      if (!mounted) return;

      if (createdEvent != null) {
        // The draft exists even if the image upload failed.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Event draft was created, but image upload failed: $e',
            ),
          ),
        );

        Navigator.pop(context, createdEvent);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Create Event')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Event Information',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 22),

              // EVENT IMAGE
              _label('Event Cover Image (Optional)'),

              GestureDetector(
                onTap: _loading ? null : _pickEventImage,
                child: Container(
                  width: double.infinity,
                  height: 190,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _selectedImage == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 48,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Tap to select event cover image',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'JPG, PNG or WebP • Maximum 5 MB',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File(_selectedImage!.path),
                              fit: BoxFit.cover,
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Row(
                                children: [
                                  IconButton.filled(
                                    tooltip: 'Change image',
                                    onPressed: _loading
                                        ? null
                                        : _pickEventImage,
                                    icon: const Icon(Icons.edit),
                                  ),
                                  const SizedBox(width: 5),
                                  IconButton.filled(
                                    tooltip: 'Remove image',
                                    onPressed: _loading
                                        ? null
                                        : _removeEventImage,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),

              const SizedBox(height: 22),

              _label('Event Title'),
              TextFormField(
                controller: _titleController,
                decoration: _decoration('Enter event title', Icons.event),
                validator: (value) => value == null || value.trim().isEmpty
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

              _label('Community (Optional)'),

              if (_loadingCommunities)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator(),
                )
              else if (_communityError != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _communityError!,
                        style: TextStyle(color: colorScheme.onSurface),
                      ),
                      TextButton.icon(
                        onPressed: _loadCommunities,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry loading communities'),
                      ),
                    ],
                  ),
                )
              else if (_communities.isNotEmpty)
                DropdownButtonFormField<String?>(
                  initialValue: _selectedCommunityId,
                  decoration: _decoration(
                    'Select community',
                    Icons.groups_outlined,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No community (Independent Event)'),
                    ),
                    ..._communities.map((community) {
                      return DropdownMenuItem<String?>(
                        value: community.communityId,
                        child: Text(
                          community.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedCommunityId = value;
                    });
                  },
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No communities available. You can create an independent event.',
                        ),
                      ),
                    ],
                  ),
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
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Venue is required'
                    : null,
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _selectVenueOnMap,
                  icon: const Icon(Icons.map_outlined),
                  label: Text(
                    _latitude == null
                        ? 'Select Venue on Map'
                        : 'Change Venue Location',
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(15),
                  ),
                ),
              ),

              if (_latitude != null && _longitude != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_on, color: colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Location selected\n'
                          'Lat: ${_latitude!.toStringAsFixed(6)}\n'
                          'Long: ${_longitude!.toStringAsFixed(6)}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove selected location',
                        onPressed: _clearMapLocation,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ],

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

              _label('Who can see this event?'),
              DropdownButtonFormField<EventVisibility>(
                isExpanded: true,
                initialValue: _visibility,
                decoration: _decoration(
                  'Event visibility',
                  Icons.visibility_outlined,
                ),
                items: const [
                  DropdownMenuItem(
                    value: EventVisibility.public,
                    child: Text('Public — everyone can discover it'),
                  ),
                  DropdownMenuItem(
                    value: EventVisibility.community,
                    child: Text('Community — members only'),
                  ),
                  DropdownMenuItem(
                    value: EventVisibility.private,
                    child: Text('Private — host, staff and registered attendees'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _visibility = value);
                },
              ),
              const SizedBox(height: 8),
              Text(
                _visibility == EventVisibility.public
                    ? 'Your event can appear in public event discovery.'
                    : _visibility == EventVisibility.community
                    ? 'Only members of the selected community can view this event.'
                    : 'Only the host, assigned staff and already registered attendees can view it. New registrations are blocked while private.',
                style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 18),

              _label('Start Date'),
              _dateButton(_formatDate(_startDate), () => _selectDate(true)),

              const SizedBox(height: 16),

              _label('End Date'),
              _dateButton(_formatDate(_endDate), () => _selectDate(false)),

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
                      ? const CircularProgressIndicator(color: Colors.white)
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
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }

  Widget _dateButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : onPressed,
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
    final theme = Theme.of(context);

    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: theme.colorScheme.primary),
      filled: true,
      fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
        alpha: 0.45,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }
}
