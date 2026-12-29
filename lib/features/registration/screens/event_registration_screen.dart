import 'package:flutter/material.dart';

import '../../events/services/event_service.dart';
import '../../events/models/event_model.dart';
import '../models/registration_model.dart';
import '../services/registration_service.dart';
import '../services/ticket_service.dart';
import 'digital_ticket_screen.dart';

class EventRegistrationScreen extends StatefulWidget {
  final String eventId;
  final String currentUserId;

  const EventRegistrationScreen({
    super.key,
    required this.eventId,
    required this.currentUserId,
  });

  @override
  State<EventRegistrationScreen> createState() =>
      _EventRegistrationScreenState();
}

class _EventRegistrationScreenState extends State<EventRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  EventModel? _event;
  RegistrationModel? _registration;

  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final event = await EventService.instance.getEventById(widget.eventId);

      if (event == null) {
        if (!mounted) return;

        setState(() {
          _event = null;
          _isLoading = false;
        });
        return;
      }

      final registrations = await RegistrationService.instance
          .getRegistrationsByUser(widget.currentUserId);

      RegistrationModel? existingRegistration;

      for (final registration in registrations) {
        if (registration.eventId == widget.eventId &&
            registration.status != RegistrationStatus.cancelled) {
          existingRegistration = registration;
          break;
        }
      }

      if (!mounted) return;

      setState(() {
        _event = event;
        _registration = existingRegistration;

        if (existingRegistration != null) {
          _nameController.text = existingRegistration.attendeeName;
          _emailController.text = existingRegistration.attendeeEmail;
        }

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Unable to load registration details. Please try again.';
      });
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await RegistrationService.instance.registerForEvent(
        eventId: widget.eventId,
        userId: widget.currentUserId,
        attendeeName: _nameController.text.trim(),
        attendeeEmail: _emailController.text.trim(),
      );

      if (result == null) {
        throw Exception('Registration failed. Please try again.');
      }

      final ticket = await TicketService.instance.createTicketForRegistration(
        result,
      );

      if (!mounted) return;

      setState(() {
        _registration = result;
        _isSubmitting = false;
      });

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => DigitalTicketScreen(ticket: ticket),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _openTicket() async {
    if (_registration == null) return;

    try {
      final ticket = await TicketService.instance.getTicketByRegistrationId(
        _registration!.registrationId,
      );

      if (!mounted) return;

      if (ticket == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Ticket not found.')));
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DigitalTicketScreen(ticket: ticket),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to open ticket: $error')));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registration')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registration')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadData,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final event = _event;

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registration')),
        body: const Center(child: Text('Event not found.')),
      );
    }

    if (event.status != EventStatus.published) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registration')),
        body: const Center(
          child: Text('This event is not open for registration.'),
        ),
      );
    }

    // Use the persisted registration cutoff (which may differ from the event start).
    // Existing registrants can still open their ticket after registration closes.
    final registrationDeadline = event.registrationDeadline ?? event.startDate;
    if (_registration == null && !DateTime.now().isBefore(registrationDeadline.toLocal())) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registration Closed')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Registration for this event has closed.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Registration'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.title,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(event.venue, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 28),
              if (_registration != null) ...[
                const Center(
                  child: Icon(
                    Icons.check_circle,
                    color: Colors.green,
                    size: 55,
                  ),
                ),
                const SizedBox(height: 12),
                const Center(
                  child: Text(
                    'You are already registered!',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openTicket,
                    icon: const Icon(Icons.qr_code),
                    label: const Text('View My Digital Ticket'),
                  ),
                ),
              ] else ...[
                const Text(
                  'Attendee Details',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null ||
                        !value.contains('@') ||
                        !value.contains('.')) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _register,
                    icon: _isSubmitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.confirmation_number),
                    label: Text(
                      _isSubmitting ? 'Registering...' : 'Register Now',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
