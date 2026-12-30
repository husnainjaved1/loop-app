import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/demo_banner.dart';
import '../domain/live_models.dart';
import 'live_providers.dart';

/// LIVE (Week 5): chal rahi live rooms ki list + Go LIVE button.
/// LiveKit free minutes sirf 5,000/month hain, is liye ek live
/// 30 minute tak limited hai (host screen par timer chalta hai).
class LiveScreen extends ConsumerWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rooms = ref.watch(liveRoomsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('LIVE')),
      body: Column(
        children: [
          const DemoBanner(),
          Expanded(
            child: rooms.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Live rooms load nahi hue.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => ref.invalidate(liveRoomsProvider),
                      child: const Text('Dobara try karo'),
                    ),
                  ],
                ),
              ),
              data: (list) => RefreshIndicator(
                onRefresh: () async => ref.invalidate(liveRoomsProvider),
                child: list.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 160),
                          Icon(
                            Icons.live_tv_outlined,
                            size: 64,
                            color: Colors.white38,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'Abhi koi LIVE nahi hai.\n'
                            'Pehli live tum shuru karo!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        itemBuilder: (context, index) =>
                            _LiveRoomCard(room: list[index]),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => context.push('/live/host'),
                    icon: const Icon(Icons.live_tv),
                    label: const Text('Go LIVE'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppConfig.demoMode
                      ? 'Demo mode: demo live rooms dikh rahi hain.'
                      : 'Ek live max 30 minute (free minutes ki hifazat).',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveRoomCard extends StatelessWidget {
  const _LiveRoomCard({required this.room});

  final LiveRoomInfo room;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundImage: room.hostPhotoUrl != null
                  ? NetworkImage(room.hostPhotoUrl!)
                  : null,
              child: room.hostPhotoUrl == null
                  ? const Icon(Icons.person, size: 28)
                  : null,
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'LIVE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
        title: Text(
          '@${room.hostUsername ?? 'loop_user'}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          room.title.isEmpty ? 'LIVE hai' : room.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.remove_red_eye, size: 18),
            const SizedBox(width: 4),
            Text('${room.viewerCount}'),
          ],
        ),
        onTap: () => context.push('/live/room/${room.id}', extra: room),
      ),
    );
  }
}
