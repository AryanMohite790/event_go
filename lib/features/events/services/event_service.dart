import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../models/event_model.dart';

class EventService {
  EventService._internal();

  static final EventService instance = EventService._internal();

  static const String _table = 'events';

  SupabaseClient get _db => SupabaseService.client;

  String _generateEventId() {
    return 'EVT-${DateTime.now().microsecondsSinceEpoch}-'
        '${Random.secure().nextInt(9000) + 1000}';
  }

  // CREATE EVENT
  Future<EventModel> createEvent({
    String? communityId,
    required String hostUserId,
    required String title,
    required String description,
    required String category,
    required String venue,
    required DateTime startDate,
    required DateTime endDate,
    required int capacity,
    double? latitude,
    double? longitude,
    String? imageUrl,
    EventVisibility visibility = EventVisibility.public,
  }) async {
    if (hostUserId.trim().isEmpty || title.trim().isEmpty) {
      throw ArgumentError('Host and event title are required.');
    }

    if (startDate.isAfter(endDate)) {
      throw ArgumentError('End date must be after start date.');
    }

    if (capacity <= 0) {
      throw ArgumentError('Capacity must be greater than zero.');
    }

    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Both location coordinates are required.');
    }

    final event = EventModel(
      eventId: _generateEventId(),
      communityId: communityId == null || communityId.trim().isEmpty
          ? null
          : communityId.trim(),
      hostUserId: hostUserId.trim(),
      title: title.trim(),
      description: description.trim(),
      category: category.trim(),
      venue: venue.trim(),
      latitude: latitude,
      longitude: longitude,
      imageUrl: imageUrl,
      startDate: startDate,
      endDate: endDate,
      capacity: capacity,
      status: EventStatus.draft,
      visibility: visibility,
      createdAt: DateTime.now(),
    );

    await SupabaseService.guard(
      () => _db.from(_table).insert(RowMapper.toRow(event.toMap())),
    );

    return event;
  }

  // GET ALL EVENTS
  Future<List<EventModel>> getAllEvents() {
    return _list(
      _db.from(_table).select().order('created_at', ascending: false),
    );
  }

  // GET EVENT BY ID
  Future<EventModel?> getEventById(String eventId) async {
    if (eventId.trim().isEmpty) return null;

    final row = await SupabaseService.guard(
      () => _db.from(_table).select().eq('event_id', eventId).maybeSingle(),
    );

    return row == null ? null : _fromRow(row);
  }

  // GET EVENTS CREATED BY HOST
  Future<List<EventModel>> getEventsByHost(String hostUserId) {
    if (hostUserId.trim().isEmpty) {
      return Future.value([]);
    }

    return _list(
      _db
          .from(_table)
          .select()
          .eq('host_user_id', hostUserId)
          .order('created_at', ascending: false),
    );
  }

  // GET EVENTS OF A COMMUNITY
  Future<List<EventModel>> getEventsByCommunity(String communityId) {
    if (communityId.trim().isEmpty) {
      return Future.value([]);
    }

    return _list(
      _db
          .from(_table)
          .select()
          .eq('community_id', communityId)
          .order('created_at', ascending: false),
    );
  }

  Future<List<EventModel>> getEventsByIds(List<String> eventIds) {
    final ids = eventIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (ids.isEmpty) return Future.value([]);

    return _list(
      _db.from(_table).select().inFilter('event_id', ids),
    );
  }

  // GET EVENTS FOR MULTIPLE COMMUNITIES IN ONE REQUEST
  Future<List<EventModel>> getEventsByCommunities(List<String> communityIds) {
    final ids = communityIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (ids.isEmpty) return Future.value([]);

    return _list(
      _db
          .from(_table)
          .select()
          .inFilter('community_id', ids)
          .order('start_date', ascending: true),
    );
  }

  // GET PUBLISHED EVENTS
  Future<List<EventModel>> getPublishedEvents() {
    return _list(
      _db
          .from(_table)
          .select()
          .eq('status', EventStatus.published.name)
          .eq('visibility', EventVisibility.public.name)
          .order('start_date', ascending: true),
    );
  }

  // UPDATE EVENT
  Future<bool> updateEvent({
    required String eventId,
    required String hostUserId,
    required EventModel updatedEvent,
  }) async {
    if (eventId.trim().isEmpty ||
        hostUserId.trim().isEmpty ||
        updatedEvent.eventId != eventId ||
        updatedEvent.hostUserId != hostUserId ||
        updatedEvent.title.trim().isEmpty ||
        updatedEvent.capacity <= 0 ||
        updatedEvent.startDate.isAfter(updatedEvent.endDate)) {
      return false;
    }

    final payload = RowMapper.toRow({
      'communityId': updatedEvent.communityId,
      'title': updatedEvent.title.trim(),
      'description': updatedEvent.description.trim(),
      'category': updatedEvent.category.trim(),
      'venue': updatedEvent.venue.trim(),
      'latitude': updatedEvent.latitude,
      'longitude': updatedEvent.longitude,
      'imageUrl': updatedEvent.imageUrl,
      'startDate': updatedEvent.startDate.toIso8601String(),
      'endDate': updatedEvent.endDate.toIso8601String(),
      'capacity': updatedEvent.capacity,
      'status': updatedEvent.status.name,
      'visibility': updatedEvent.visibility.name,
    });

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .update(payload)
          .eq('event_id', eventId)
          .eq('host_user_id', hostUserId)
          .select('event_id'),
    );

    return rows.isNotEmpty;
  }

  // PUBLISH EVENT
  Future<bool> publishEvent({
    required String eventId,
    required String hostUserId,
  }) async {
    if (eventId.trim().isEmpty || hostUserId.trim().isEmpty) {
      return false;
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .update({'status': EventStatus.published.name})
          .eq('event_id', eventId)
          .eq('host_user_id', hostUserId)
          .eq('status', EventStatus.draft.name)
          .select('event_id'),
    );

    return rows.isNotEmpty;
  }

  // CANCEL EVENT
  Future<bool> cancelEvent({
    required String eventId,
    required String hostUserId,
  }) async {
    if (eventId.trim().isEmpty || hostUserId.trim().isEmpty) {
      return false;
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .update({'status': EventStatus.cancelled.name})
          .eq('event_id', eventId)
          .eq('host_user_id', hostUserId)
          .neq('status', EventStatus.cancelled.name)
          .neq('status', EventStatus.completed.name)
          .select('event_id'),
    );

    return rows.isNotEmpty;
  }

  // DELETE EVENT
  Future<bool> deleteEvent({
    required String eventId,
    required String hostUserId,
  }) async {
    if (eventId.trim().isEmpty || hostUserId.trim().isEmpty) {
      return false;
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .delete()
          .eq('event_id', eventId)
          .eq('host_user_id', hostUserId)
          .select('event_id'),
    );

    return rows.isNotEmpty;
  }

  // INTERNAL HELPERS
  Future<List<EventModel>> _list(
    Future<List<Map<String, dynamic>>> query,
  ) async {
    final rows = await SupabaseService.guard(() => query);
    return rows.map(_fromRow).toList();
  }

  EventModel _fromRow(Map<String, dynamic> row) {
    return EventModel.fromMap(RowMapper.fromRow(row));
  }
}
