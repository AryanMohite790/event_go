import 'dart:math';

import '../../../core/services/local_storage_service.dart';
import '../../notifications/models/notification_model.dart';
import '../../notifications/services/notification_service.dart';
import '../models/event_model.dart';
import 'community_service.dart';

class EventService {
  EventService._internal();
  static final EventService instance = EventService._internal();
  static const _key = 'events';
  final _storage = LocalStorageService.instance;
  String _generateEventId() =>
      'EVT-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(9000) + 1000}';

  Future<EventModel> createEvent(
      {required String communityId,
      required String hostUserId,
      required String title,
      required String description,
      required String category,
      required String venue,
      required DateTime startDate,
      required DateTime endDate,
      required int capacity}) async {
    if (hostUserId.trim().isEmpty ||
        communityId.trim().isEmpty ||
        title.trim().isEmpty) {
      throw ArgumentError('Host, community, and event title are required.');
    }
    if (startDate.isAfter(endDate)) {
      throw ArgumentError('End date must be after start date.');
    }
    if (capacity <= 0) {
      throw ArgumentError('Capacity must be greater than zero.');
    }
    final event = EventModel(
        eventId: _generateEventId(),
        communityId: communityId,
        hostUserId: hostUserId,
        title: title.trim(),
        description: description.trim(),
        category: category.trim(),
        venue: venue.trim(),
        startDate: startDate,
        endDate: endDate,
        capacity: capacity,
        status: EventStatus.draft,
        createdAt: DateTime.now());
    await _storage.updateData(_key, (items) => items.add(event.toMap()));
    return event;
  }

  Future<List<EventModel>> getAllEvents() async =>
      _read()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  Future<EventModel?> getEventById(String eventId) async {
    for (final event in _read()) {
      if (event.eventId == eventId) return event;
    }
    return null;
  }

  Future<List<EventModel>> getEventsByHost(String hostUserId) async =>
      _sortNewest(_read().where((e) => e.hostUserId == hostUserId).toList());
  Future<List<EventModel>> getEventsByCommunity(String communityId) async =>
      _sortNewest(_read().where((e) => e.communityId == communityId).toList());
  Future<List<EventModel>> getPublishedEvents() async =>
      _read().where((e) => e.status == EventStatus.published).toList()
        ..sort((a, b) => a.startDate.compareTo(b.startDate));

  Future<bool> updateEvent(
          {required String eventId,
          required String hostUserId,
          required EventModel updatedEvent}) async =>
      _storage.updateData(_key, (items) {
        final i = items.indexWhere((item) => item['eventId'] == eventId);
        if (i < 0 ||
            updatedEvent.eventId != eventId ||
            updatedEvent.hostUserId != hostUserId ||
            items[i]['hostUserId'] != hostUserId ||
            updatedEvent.title.trim().isEmpty ||
            updatedEvent.capacity <= 0 ||
            updatedEvent.startDate.isAfter(updatedEvent.endDate)) {
          return false;
        }
        items[i] = updatedEvent.toMap();
        return true;
      });

  Future<bool> publishEvent(
      {required String eventId, required String hostUserId}) async {
    final event = await getEventById(eventId);
    if (event == null ||
        event.hostUserId != hostUserId ||
        event.status != EventStatus.draft) {
      return false;
    }
    final community =
        await CommunityService.instance.getCommunityById(event.communityId);
    final saved = await _setStatus(eventId, hostUserId, EventStatus.published);
    if (!saved) return false;
    if (community != null) {
      for (final memberId
          in community.memberIds.where((id) => id != hostUserId)) {
        await NotificationService.instance.addNotification(
            userId: memberId,
            actorUserId: hostUserId,
            eventId: event.eventId,
            title: 'New Event Published',
            message: '${event.title} has been published in your community.',
            type: AppNotificationType.eventPublished);
      }
    }
    return true;
  }

  Future<bool> cancelEvent(
      {required String eventId, required String hostUserId}) async {
    final event = await getEventById(eventId);
    if (event == null ||
        event.hostUserId != hostUserId ||
        event.status == EventStatus.cancelled ||
        event.status == EventStatus.completed) {
      return false;
    }
    return _setStatus(eventId, hostUserId, EventStatus.cancelled);
  }

  Future<bool> deleteEvent(
          {required String eventId, required String hostUserId}) async =>
      _storage.updateData(_key, (items) {
        final i = items.indexWhere((item) => item['eventId'] == eventId);
        if (i < 0 || items[i]['hostUserId'] != hostUserId) return false;
        items.removeAt(i);
        return true;
      });

  Future<bool> _setStatus(
          String eventId, String hostUserId, EventStatus status) async =>
      _storage.updateData(_key, (items) {
        final i = items.indexWhere((item) => item['eventId'] == eventId);
        if (i < 0 || items[i]['hostUserId'] != hostUserId) return false;
        items[i] =
            EventModel.fromMap(items[i]).copyWith(status: status).toMap();
        return true;
      });
  List<EventModel> _read() =>
      _storage.getData(_key).map(EventModel.fromMap).toList();
  List<EventModel> _sortNewest(List<EventModel> events) =>
      events..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
