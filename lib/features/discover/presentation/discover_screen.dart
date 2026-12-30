import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/demo_banner.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../social/presentation/social_providers.dart';
import '../../video/domain/video_post.dart';
import '../../video/presentation/video_grid.dart';
import '../../video/presentation/video_providers.dart';

/// Discover (Week 3): search bar — users (username/display name) aur
/// videos (caption) search; search khaali ho to trending videos grid.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _searching = false;
  List<AppUser> _users = [];
  List<VideoPost> _videos = [];
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    setState(() {}); // clear button dikhane ke liye
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _search(value.trim());
    });
  }

  Future<void> _search(String query) async {
    setState(() {
      _query = query;
      _error = null;
    });
    if (query.isEmpty) {
      setState(() {
        _users = [];
        _videos = [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    try {
      final repo = ref.read(socialRepositoryProvider);
      final results = await Future.wait([
        repo.searchUsers(query),
        repo.searchVideos(query),
      ]);
      if (!mounted || _query != query) return;
      setState(() {
        _users = results[0] as List<AppUser>;
        _videos = results[1] as List<VideoPost>;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = 'Search nahi hui. Internet check karke dobara try karo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Blocked users/videos search results se hide (Hafta 6).
    final blocked = ref.watch(blockedIdsProvider).value ?? const <String>{};
    final users = _users.where((u) => !blocked.contains(u.uid)).toList();
    final videos =
        _videos.where((v) => !blocked.contains(v.ownerId)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Discover')),
      body: Column(
        children: [
          const DemoBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Users ya videos search karo',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _search('');
                        },
                      ),
                filled: true,
                fillColor: const Color(0xFF232329),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? const _Trending()
                : _searching
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white60),
                      ),
                    ),
                  )
                : users.isEmpty && videos.isEmpty
                ? const Center(
                    child: Text(
                      'Kuch nahi mila. Doosra lafz try karo.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                : ListView(
                    children: [
                      if (users.isNotEmpty) ...[
                        const _SectionTitle('Users'),
                        for (final user in users) _UserTile(user: user),
                      ],
                      if (videos.isNotEmpty) ...[
                        const _SectionTitle('Videos'),
                        VideoGridPosts(posts: videos),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: const Color(0xFF232329),
        backgroundImage: user.photoUrl != null && user.photoUrl!.isNotEmpty
            ? NetworkImage(user.photoUrl!)
            : null,
        child: user.photoUrl == null || user.photoUrl!.isEmpty
            ? const Icon(Icons.person, color: Colors.white54)
            : null,
      ),
      title: Text(
        user.displayName.isEmpty ? '@${user.username ?? ''}' : user.displayName,
      ),
      subtitle: Text(
        '@${user.username ?? ''} · ${user.followersCount} followers',
        style: const TextStyle(color: Colors.white60),
      ),
      onTap: () => context.push('/user/${user.uid}'),
    );
  }
}

/// Search khaali ho to trending (sab se zyada likes wali) videos.
class _Trending extends ConsumerWidget {
  const _Trending();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authStateProvider).value;
    final blocked = ref.watch(blockedIdsProvider).value ?? const <String>{};
    final trending = ref.watch(_trendingProvider(me?.uid));
    return trending.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Trending videos load nahi huin.',
              style: TextStyle(color: Colors.white60),
            ),
            TextButton(
              onPressed: () => ref.invalidate(_trendingProvider(me?.uid)),
              child: const Text('Dobara try karo'),
            ),
          ],
        ),
      ),
      data: (posts) => ListView(
        children: [
          const _SectionTitle('Trending'),
          VideoGridPosts(
            posts: posts.where((v) => !blocked.contains(v.ownerId)).toList(),
            emptyText: 'Abhi koi video nahi hai. Pehli video tum upload karo!',
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

final _trendingProvider = FutureProvider.family<List<VideoPost>, String?>((
  ref,
  userId,
) {
  return ref
      .watch(videoRepositoryProvider)
      .fetchFeed(offset: 0, limit: 30, currentUserId: userId);
});
