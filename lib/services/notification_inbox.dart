import 'dart:async';

import 'package:flutter/foundation.dart';

import 'notification_api_service.dart';

/// Polls the inbox so a new notification shows up without opening the tab.
///
/// Under many concurrent sessions, a short `fresh: true` poll stampedes the API.
/// Periodic ticks reuse the GET cache; resume / pull-to-refresh force a fresh read.
class NotificationInbox extends ChangeNotifier {
  NotificationInbox({
    NotificationApiService? service,
    this.onArrived,
    Duration pollEvery = const Duration(seconds: 30),
  })  : _service = service ?? NotificationApiService(),
        _pollEvery = pollEvery;

  static final NotificationInbox instance = NotificationInbox();

  final NotificationApiService _service;
  final Duration _pollEvery;
  void Function(NotificationItem item)? onArrived;

  List<NotificationItem> items = const [];
  bool hasLoaded = false;
  bool get hasError => _error;
  int get unread => items.where((item) => !item.isRead).length;

  Timer? _timer;
  bool _inFlight = false;
  bool _primed = false;
  bool _paused = false;
  bool _error = false;
  int _generation = 0;
  final Set<String> _knownIds = {};
  String _fingerprint = '';

  void start() {
    _paused = false;
    if (_timer != null) return;
    unawaited(refresh(fresh: true));
    _timer = Timer.periodic(_pollEvery, (_) {
      if (_paused) return;
      // Cached GET — avoids bypassing AlloApi's 25s TTL on every tick.
      unawaited(refresh(fresh: false));
    });
  }

  void pause() {
    _paused = true;
  }

  void resume() {
    _paused = false;
    unawaited(refresh(fresh: true));
  }

  void stop() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _paused = false;
    _primed = false;
    _knownIds.clear();
    _fingerprint = '';
    items = const [];
    hasLoaded = false;
    _error = false;
    notifyListeners();
  }

  Future<void> refresh({bool fresh = true}) async {
    if (_inFlight) return;
    _inFlight = true;
    final generation = _generation;
    try {
      final list = await _service.listNotifications(fresh: fresh);
      if (generation != _generation) return;
      final arrived = _primed
          ? [
              for (final item in list)
                if (!_knownIds.contains(item.id) && !item.isRead) item,
            ]
          : const <NotificationItem>[];
      _knownIds
        ..clear()
        ..addAll(list.map((item) => item.id));
      _primed = true;
      final nextFingerprint = _itemsFingerprint(list);
      final changed = nextFingerprint != _fingerprint || !hasLoaded || _error;
      items = list;
      hasLoaded = true;
      _error = false;
      _fingerprint = nextFingerprint;
      if (changed) notifyListeners();
      for (final item in arrived.take(3)) {
        onArrived?.call(item);
      }
    } catch (_) {
      final shouldNotify = !hasLoaded || !_error;
      _error = !hasLoaded;
      if (shouldNotify) notifyListeners();
    } finally {
      _inFlight = false;
    }
  }

  static String _itemsFingerprint(List<NotificationItem> list) {
    final buffer = StringBuffer('${list.length}');
    for (final item in list) {
      buffer.write('|${item.id}:${item.isRead ? 1 : 0}');
    }
    return buffer.toString();
  }

  void markAllReadLocal() {
    items = [for (final item in items) item.copyWith(isRead: true)];
    _fingerprint = _itemsFingerprint(items);
    notifyListeners();
  }

  void markReadLocal(String id) {
    items = [
      for (final item in items)
        if (item.id == id) item.copyWith(isRead: true) else item,
    ];
    _fingerprint = _itemsFingerprint(items);
    notifyListeners();
  }

  void removeLocal(String id) {
    items = [for (final item in items) if (item.id != id) item];
    _knownIds.remove(id);
    _fingerprint = _itemsFingerprint(items);
    notifyListeners();
  }
}
