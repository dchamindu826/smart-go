import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config.dart';

/// One position message from server.js ('position' event).
class BusPosition {
  BusPosition({
    required this.busId,
    required this.lat,
    required this.lng,
    this.speed,
    this.heading,
    this.accuracy,
    required this.ts,
    this.train = false,
    this.label,
    this.demo = false,
  });

  /// A train rather than a bus.
  final bool train;

  /// Short name to show (route number for buses, line name for trains); null means [busId].
  final String? label;

  /// From the admin web's demo simulation, not a real vehicle.
  final bool demo;

  /// What to call this vehicle on screen.
  String get name => label ?? busId;

  final String busId;
  final double lat;
  final double lng;

  /// Metres per second.
  final double? speed;

  /// Degrees from north, clockwise.
  final double? heading;
  final double? accuracy;
  final DateTime ts;

  static double? _num(dynamic v) => v is num ? v.toDouble() : null;

  static BusPosition? fromJson(dynamic data) {
    if (data is! Map) return null;
    final lat = _num(data['lat']);
    final lng = _num(data['lng']);
    if (lat == null || lng == null) return null;
    final ts = _num(data['ts']);
    return BusPosition(
      busId: '${data['busId'] ?? ''}',
      lat: lat,
      lng: lng,
      speed: _num(data['speed']),
      heading: _num(data['heading']),
      accuracy: _num(data['accuracy']),
      train: data['kind'] == 'train',
      label: data['label'] is String && (data['label'] as String).isNotEmpty ? data['label'] as String : null,
      demo: data['demo'] == true,
      ts: ts == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(ts.toInt()),
    );
  }
}

enum LiveStatus { connecting, connected, offline }

/// Talks to the live tracking server with Socket.IO.
/// Passengers send 'watch' with a bus id and receive 'position' events.
class LiveService {
  LiveService({String? serverUrl}) : _url = serverUrl ?? AppConfig.serverUrl;

  final String _url;
  io.Socket? _socket;
  String? _busId;
  bool _all = false;

  final _positions = StreamController<BusPosition>.broadcast();
  final _status = StreamController<LiveStatus>.broadcast();
  final _offline = StreamController<String>.broadcast();

  Stream<BusPosition> get positions => _positions.stream;
  Stream<LiveStatus> get status => _status.stream;

  /// Bus ids that stopped sharing their location.
  Stream<String> get offline => _offline.stream;

  String get serverUrl => _url;

  void connect() {
    if (_socket != null) return;
    _status.add(LiveStatus.connecting);
    final socket = io.io(
      _url,
      io.OptionBuilder()
          .setTransports(['websocket'])
          // Own connection, separate from bus mode's connection to the same server.
          .enableForceNew()
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(3000)
          .setTimeout(8000)
          .build(),
    );
    socket.onConnect((_) {
      _status.add(LiveStatus.connected);
      final id = _busId;
      if (_all) {
        socket.emit('watch:all');
      } else if (id != null) {
        socket.emit('watch', id);
      }
    });
    socket.onDisconnect((_) => _status.add(LiveStatus.offline));
    socket.onConnectError((_) => _status.add(LiveStatus.offline));
    socket.on('position', (data) {
      final pos = BusPosition.fromJson(data);
      if (pos != null && (_all || _busId == null || pos.busId == _busId)) _positions.add(pos);
    });
    socket.on('bus:offline', (data) {
      final id = data is Map ? '${data['busId'] ?? ''}' : '';
      if (id.isNotEmpty) _offline.add(id);
    });
    socket.connect();
    _socket = socket;
  }

  /// Follow one bus. The server sends its last known position straight away.
  void watch(String busId) {
    _all = false;
    _busId = busId.trim();
    final socket = _socket;
    if (socket != null && socket.connected) socket.emit('watch', _busId);
  }

  /// Every live bus: the server sends what is live now, then every update from every bus.
  void watchAll() {
    _all = true;
    _busId = null;
    final socket = _socket;
    if (socket != null && socket.connected) socket.emit('watch:all');
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
    _positions.close();
    _status.close();
    _offline.close();
  }
}
