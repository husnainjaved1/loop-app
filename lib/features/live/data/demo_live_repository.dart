import 'dart:async';
import 'dart:math';

import '../../auth/domain/app_user.dart';
import '../domain/live_models.dart';
import 'live_repository.dart';

/// Demo mode (keys na hon): demo live rooms + local chat jo khud
/// messages bhejti rehti hai, taake LIVE screen zinda lage. Asal
/// streaming nahi hoti — Go LIVE par demo message aata hai.
class DemoLiveRepository implements LiveRepository {
  final List<LiveRoomInfo> _rooms = [
    LiveRoomInfo(
      id: 'demo-live-1',
      hostId: 'demo-creator',
      title: 'Flutter seekho mere saath — sawal jawab',
      viewerCount: 128,
      hostUsername: 'loop_creator',
      hostDisplayName: 'Loop Creator',
      startedAt: DateTime.now().subtract(const Duration(minutes: 12)),
    ),
    LiveRoomInfo(
      id: 'demo-live-2',
      hostId: 'demo-foodie',
      title: 'Aaj ki recipe LIVE bana raha hoon',
      viewerCount: 57,
      hostUsername: 'foodie_pk',
      hostDisplayName: 'Foodie PK',
      startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
    ),
  ];

  final Map<String, List<LiveChatMessage>> _chat = {};
  final Map<String, StreamController<LiveChatMessage>> _controllers = {};
  int _seq = 0;

  static const _demoLines = [
    ('foodie_pk', 'Assalam o alaikum sab ko!'),
    ('demo_user', 'Bohat khoob, maza aa raha hai'),
    ('loop_creator', 'Sawal likho, jawab deta hoon'),
    ('foodie_pk', 'Camera quality bohat achi hai'),
    ('demo_user', 'Pakistan se salam!'),
    ('loop_creator', 'Follow kar lo, roz LIVE aata hoon'),
  ];

  StreamController<LiveChatMessage> _controllerFor(String roomId) {
    return _controllers.putIfAbsent(roomId, () {
      late StreamController<LiveChatMessage> controller;
      Timer? timer;
      var index = Random().nextInt(_demoLines.length);
      controller = StreamController<LiveChatMessage>.broadcast(
        onListen: () {
          timer = Timer.periodic(const Duration(seconds: 4), (_) {
            final (username, body) = _demoLines[index % _demoLines.length];
            index++;
            final message = LiveChatMessage(
              id: 'demo-chat-${_seq++}',
              roomId: roomId,
              userId: 'demo-$username',
              body: body,
              username: username,
              createdAt: DateTime.now(),
            );
            _chat.putIfAbsent(roomId, () => []).add(message);
            if (!controller.isClosed) controller.add(message);
          });
        },
        onCancel: () => timer?.cancel(),
      );
      return controller;
    });
  }

  @override
  Future<List<LiveRoomInfo>> fetchLiveRooms() async => List.of(_rooms);

  @override
  Future<LiveRoomInfo> createRoom({
    required AppUser host,
    required String title,
  }) async {
    throw Exception(
      'Demo mode mein asal LIVE nahi hoti. '
      'Supabase + LiveKit keys ke saath app chalao.',
    );
  }

  @override
  Future<void> endRoom(String roomId) async {
    _rooms.removeWhere((room) => room.id == roomId);
  }

  @override
  Future<String> fetchToken({
    required String roomName,
    required String role,
  }) async {
    throw Exception('Demo mode mein LiveKit token nahi milta.');
  }

  @override
  Future<void> adjustViewerCount(String roomId, int delta) async {
    final i = _rooms.indexWhere((room) => room.id == roomId);
    if (i >= 0) {
      final room = _rooms[i];
      _rooms[i] = room.copyWith(
        viewerCount: max(0, room.viewerCount + delta),
      );
    }
  }

  @override
  Future<List<LiveChatMessage>> fetchChat(String roomId) async =>
      List.of(_chat[roomId] ?? const []);

  @override
  Future<LiveChatMessage> sendChat({
    required String roomId,
    required AppUser me,
    required String body,
  }) async {
    final message = LiveChatMessage(
      id: 'demo-chat-${_seq++}',
      roomId: roomId,
      userId: me.uid,
      body: body.trim(),
      username: me.username,
      createdAt: DateTime.now(),
    );
    _chat.putIfAbsent(roomId, () => []).add(message);
    _controllerFor(roomId).add(message);
    return message;
  }

  @override
  Stream<LiveChatMessage> watchChat(String roomId) =>
      _controllerFor(roomId).stream;
}
