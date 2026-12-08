import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'drive_simulator.dart';
import 'eta.dart';

enum ShareStatus { idle, connecting, waitingGps, sharing, reconnecting, wrongKey }

/// Turns this phone into a bus: reads GPS and sends 'bus:update' to the server every 2 s,
/// the same messages that public/bus.html sends.
///
/// Keeps working when the screen is locked or another app is open:
/// on Android it runs as a foreground service with a notification,
/// on iPhone it uses background location (the blue location pill shows).
class BusShareService {
  BusShareService({
    required this.serverUrl,
    required this.busId,
    this.busKey = '',
    this.notificationTitle = 'Smart Go',
    this.notificationText = 'Sharing this bus location',
    this.simulator,
  });

  /// When set, positions come from this pretend drive instead of the phone's GPS (for testing).
  final DriveSimulator? simulator;
  Timer? _simTimer;
  int _simTicks = 0;
  final _simRandom = math.Random();

  final String serverUrl;
  final String busId;
  final String busKey;
  final String notificationTitle;
  final String notificationText;

  static const _sendEvery = Duration(seconds: 2);

  io.Socket? _socket;
  StreamSubscription<Position>? _gps;
  Timer? _timer;
  Position? _latest;
  Position? _previous;
  double? _heading;

  int sent = 0;

  /// When the last update left this phone; shown in bus mode to check sharing kept going.
  DateTime? lastSentAt;
  double? speedMps;
  double? accuracy;

  final _changes = StreamController<ShareStatus>.broadcast();
  Stream<ShareStatus> get changes => _changes.stream;
  ShareStatus _status = ShareStatus.idle;
  ShareStatus get status => _status;

  void _set(ShareStatus s) {
    _status = s;
    if (!_changes.isClosed) _changes.add(s);
  }

  Future<void> start() async {
    _set(ShareStatus.connecting);
    final socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          // A connection of its own: never share (and later close) the Live tab's connection to the same server.
          .enableForceNew()
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(3000)
          .setTimeout(8000)
          .build(),
    );
    socket.onConnect((_) {
      _updateStatus();
      _send();
    });
    socket.onConnectError((_) {
      if (_status != ShareStatus.idle && _status != ShareStatus.wrongKey) _set(ShareStatus.reconnecting);
    });
    socket.onDisconnect((_) {
      if (_status != ShareStatus.idle) _set(ShareStatus.reconnecting);
    });
    socket.on('bus:error', (code) {
      if (code == 'wrong-key') _set(ShareStatus.wrongKey);
    });
    _socket = socket;
    socket.connect();

    final sim = simulator;
    if (sim != null) {
      // Pretend drive: move every 0.5 s, read a "GPS" fix every 2 s, sometimes late like a real phone.
      _simTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        sim.step(0.5);
        _simTicks++;
        if (_simTicks % 4 != 0) return;
        if (sim.noisy && _simRandom.nextDouble() < 0.05) return;
        final f = sim.fix();
        _onFix(Position(
          latitude: f.lat,
          longitude: f.lng,
          timestamp: DateTime.now(),
          accuracy: f.accuracy,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: f.heading,
          headingAccuracy: 0,
          speed: f.speed,
          speedAccuracy: 0,
        ));
      });
      _timer = Timer.periodic(_sendEvery, (_) => _send());
      // The pretend drive does not use these GPS readings, but listening keeps the app running
      // with the screen off: Android's location service and iPhone's background location.
      _gps = Geolocator.getPositionStream(locationSettings: _settings()).listen((_) {}, onError: (_) {});
      return;
    }

    // Start with the last known position so the bus shows at once; the live GPS takes over in a few seconds.
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && _latest == null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 2)) {
        _onFix(last);
      }
    } catch (_) {
      // No last position: wait for the GPS.
    }

    _gps = Geolocator.getPositionStream(locationSettings: _settings()).listen(_onFix, onError: (_) {});
    _timer = Timer.periodic(_sendEvery, (_) => _send());
  }

  /// Connected and with a GPS fix: sharing. Connected without one yet: waiting for GPS.
  void _updateStatus() {
    if (_status == ShareStatus.idle || _status == ShareStatus.wrongKey) return;
    if (!(_socket?.connected ?? false)) return;
    _set(_latest == null ? ShareStatus.waitingGps : ShareStatus.sharing);
  }

  LocationSettings _settings() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          intervalDuration: _sendEvery,
          foregroundNotificationConfig: ForegroundNotificationConfig(
            notificationTitle: notificationTitle,
            notificationText: '$notificationText · $busId',
            notificationChannelName: 'Bus location sharing',
            enableWakeLock: true,
            enableWifiLock: true,
            setOngoing: true,
          ),
        );
      case TargetPlatform.iOS:
        return AppleSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          activityType: ActivityType.automotiveNavigation,
          pauseLocationUpdatesAutomatically: false,
          allowBackgroundLocationUpdates: true,
          showBackgroundLocationIndicator: true,
        );
      default:
        return const LocationSettings(accuracy: LocationAccuracy.bestForNavigation, distanceFilter: 0);
    }
  }

  void _onFix(Position fix) {
    final prev = _previous;
    // Skip rough fixes (worse than 50 m, e.g. indoors) once we have a good one:
    // they make the bus jump off the road.
    if (prev != null && fix.accuracy > 50 && fix.accuracy > prev.accuracy * 2) return;
    // Standing still: GPS wanders a few metres. Keep the last point so the bus does not drift.
    if (prev != null && fix.speed >= 0 && fix.speed < 0.8) {
      final drift = distanceMetres(prev.latitude, prev.longitude, fix.latitude, fix.longitude);
      if (drift < math.max(10, fix.accuracy)) {
        speedMps = 0;
        accuracy = fix.accuracy;
        return;
      }
    }
    double? speed = fix.speed >= 0 ? fix.speed : null;
    double? heading = (fix.heading >= 0 && (fix.speed) > 1) ? fix.heading : null;
    // Work out speed and heading from the previous fix when the phone does not give them.
    if (prev != null) {
      final d = distanceMetres(prev.latitude, prev.longitude, fix.latitude, fix.longitude);
      final dt = fix.timestamp.difference(prev.timestamp).inMilliseconds / 1000;
      if (speed == null && dt > 0) speed = d / dt;
      if (heading == null && d > 5) heading = _bearing(prev, fix);
    }
    _heading = heading ?? _heading;
    _previous = fix;
    _latest = fix;
    speedMps = speed;
    accuracy = fix.accuracy;
    if (_status != ShareStatus.sharing) _updateStatus();
  }

  void _send() {
    final fix = _latest;
    final socket = _socket;
    if (fix == null || socket == null || !socket.connected) return;
    socket.emit('bus:update', {
      'busId': busId,
      'key': busKey,
      'lat': fix.latitude,
      'lng': fix.longitude,
      if (speedMps != null) 'speed': speedMps!.clamp(0, 60),
      if (_heading != null) 'heading': _heading,
      'accuracy': fix.accuracy,
    });
    sent += 1;
    lastSentAt = DateTime.now();
    if (_status != ShareStatus.sharing && _status != ShareStatus.wrongKey) _set(ShareStatus.sharing);
    if (!_changes.isClosed) _changes.add(_status);
  }

  static double _bearing(Position a, Position b) {
    double rad(double d) => d * math.pi / 180;
    final y = math.sin(rad(b.longitude - a.longitude)) * math.cos(rad(b.latitude));
    final x = math.cos(rad(a.latitude)) * math.sin(rad(b.latitude)) -
        math.sin(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.cos(rad(b.longitude - a.longitude));
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  Future<void> stop() async {
    _timer?.cancel();
    _simTimer?.cancel();
    await _gps?.cancel();
    final socket = _socket;
    if (socket != null && socket.connected) socket.emit('bus:stop', {'busId': busId, 'key': busKey});
    // Give the stop message a moment to leave before closing the connection.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    socket?.dispose();
    _socket = null;
    _set(ShareStatus.idle);
  }

  void dispose() {
    _timer?.cancel();
    _simTimer?.cancel();
    _gps?.cancel();
    _socket?.dispose();
    _changes.close();
  }
}
