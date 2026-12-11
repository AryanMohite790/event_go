import 'package:material_ui/material_ui.dart';

import '../models/event_model.dart';
import '../services/event_service.dart';

class EditEventScreen extends StatefulWidget {
  final EventModel event;
  final String currentUserId;

  const EditEventScreen({
    super.key,
    required this.event,
    required this.currentUserId,
  });

  @override
  State<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends State<EditEventScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _venueController;
  late final TextEditingController _capacityController;

  late String _category;
  late DateTime _startDate;
  late DateTime _endDate;

  bool _isSaving = false;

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

    final event = widget.event;

    _titleController = TextEditingController(text: event.title);
    _descriptionController = TextEditingController(text: event.description);
    _venueController = TextEditingController(text: event.venue);
    _capacityController =
        TextEditingController(text: event.capacity.toString());

    _category = event.category;

    if (!_categories.contains(_category)) {
      _categories.add(_category);
    }

    _startDate = event.startDate;
    _endDate = event.endDate;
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
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = selected;

        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = selected;
      }
    });
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    if (_endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date cannot be before start date.'),
        ),
      );
      return;
    }

    final updatedEvent = widget.event.copyWith(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _category,
      venue: _venueController.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      capacity: int.parse(_capacityController.text.trim()),
    );

    setState(() => _isSaving = true);

    try {
      final success = await EventService.instance.updateEvent(
        eventId: widget.event.eventId,
        hostUserId: widget.currentUserId,
        updatedEvent: updatedEvent,
      );

      if (!mounted) return;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Event updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update event.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update event: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Event'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Update Event Information',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              _label('Event Title'),
              TextFormField(
                controller: _titleController,
                decoration: _decoration(
                  'Event title',
                  Icons.event,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Event title is required'
                    : null,
              ),
              const SizedBox(height: 18),
              _label('Description'),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: _decoration(
                  'Event description',
                  Icons.description_outlined,
                ),
              ),
              const SizedBox(height: 18),
              _label('Category'),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: _decoration(
                  'Category',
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
                  'Event venue',
                  Icons.location_on_outlined,
                ),
                validator: (value) => value == null || value.trim().isEmpty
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
              const SizedBox(height: 18),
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
                  onPressed: _isSaving ? null : _saveChanges,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator(
                          color: Colors.white,
                        )
                      : const Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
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
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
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
      prefixIcon: Icon(
        icon,
        color: const Color(0xFF6366F1),
      ),
      filled: true,
      fillColor: const Color(0xFFF1F5F9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }
}
