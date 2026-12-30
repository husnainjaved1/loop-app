import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/demo_banner.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../social/presentation/comments_sheet.dart';
import '../../social/presentation/safety_actions.dart';
import '../../social/presentation/social_providers.dart';
import '../../video/domain/video_post.dart';
import '../../video/presentation/video_providers.dart';

/// Home / For You feed (Week 2): vertical full-screen PageView,
/// autoplay + loop, tap pause/play, like/follow/comments/share asal
/// kaam karte hain (Week 3). Controllers: sirf current +
/// next video ke zinda rehte hain, baaki dispose.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _pageController = PageController();
  final Map<int, VideoPlayerController> _controllers = {};
  List<VideoPost> _posts = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  int _currentIndex = 0;
  bool _showPauseIcon = false;
  Set<String> _following = {};
  Set<String> _blocked = {};

  @override
  void initState() {
    super.initState();
    currentTabNotifier.addListener(_onTabChanged);
    _loadFirstPage();
  }

  @override
  void dispose() {
    currentTabNotifier.removeListener(_onTabChanged);
    _pageController.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onTabChanged() {
    final c = _controllers[_currentIndex];
    if (c == null || !c.value.isInitialized) return;
    if (currentTabNotifier.value != 0) {
      c.pause();
    } else {
      c.play();
    }
  }

  String? get _userId => ref.read(authStateProvider).value?.uid;

  Future<void> _loadFirstPage() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var posts = await ref
          .read(videoRepositoryProvider)
          .fetchFeed(offset: 0, currentUserId: _userId);
      // Follow state (avatar ke + button ke liye); fail ho to khaali.
      var following = <String>{};
      final uid = _userId;
      if (uid != null) {
        try {
          following = await ref
              .read(socialRepositoryProvider)
              .followingIds(uid);
        } catch (_) {}
      }
      // Blocked users ki videos feed se hide (Hafta 6).
      var blocked = <String>{};
      if (uid != null) {
        try {
          blocked = await ref.read(socialRepositoryProvider).blockedIds(uid);
        } catch (_) {}
      }
      posts = posts.where((p) => !blocked.contains(p.ownerId)).toList();
      if (!mounted) return;
      _following = following;
      _blocked = blocked;
      for (final c in _controllers.values) {
        c.dispose();
      }
      _controllers.clear();
      setState(() {
        _posts = posts;
        _loading = false;
        _hasMore = posts.length >= VideoLimits.feedPageSize;
        _currentIndex = 0;
      });
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      _syncControllers();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Feed load nahi hui. Internet check karke dobara try karo.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final fetched = await ref
          .read(videoRepositoryProvider)
          .fetchFeed(offset: _posts.length, currentUserId: _userId);
      final more = fetched.where((p) => !_blocked.contains(p.ownerId)).toList();
      if (!mounted) return;
      setState(() {
        _posts = [..._posts, ...more];
        _hasMore = fetched.length >= VideoLimits.feedPageSize;
      });
    } catch (_) {
      // Agli page na aaye to feed wahi ruk jati hai; user refresh kar
      // sakta hai.
    } finally {
      _loadingMore = false;
    }
  }

  /// Sirf current aur next video ke controllers rakho.
  void _syncControllers() {
    final keep = {_currentIndex, _currentIndex + 1};
    for (final index in _controllers.keys.toList()) {
      if (!keep.contains(index)) {
        _controllers.remove(index)?.dispose();
      }
    }
    for (final index in keep) {
      if (index < 0 || index >= _posts.length) continue;
      final post = _posts[index];
      if (post.isDemo || post.videoUrl.isEmpty) continue;
      if (_controllers.containsKey(index)) continue;
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(post.videoUrl),
      );
      _controllers[index] = controller;
      controller
          .initialize()
          .then((_) {
            if (!mounted) return;
            controller.setLooping(true);
            if (index == _currentIndex && currentTabNotifier.value == 0) {
              controller.play();
            }
            setState(() {});
          })
          .catchError((_) {
            if (mounted) setState(() {});
          });
    }
    final current = _controllers[_currentIndex];
    if (current != null &&
        current.value.isInitialized &&
        currentTabNotifier.value == 0) {
      current.play();
    }
    for (final entry in _controllers.entries) {
      if (entry.key != _currentIndex) entry.value.pause();
    }
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
      _showPauseIcon = false;
    });
    _syncControllers();
    if (index >= _posts.length - 3) _loadMore();
  }

  void _togglePlayPause() {
    final c = _controllers[_currentIndex];
    if (c == null || !c.value.isInitialized) return;
    setState(() {
      if (c.value.isPlaying) {
        c.pause();
        _showPauseIcon = true;
      } else {
        c.play();
        _showPauseIcon = false;
      }
    });
  }

  Future<void> _toggleLike(int index) async {
    final userId = _userId;
    final post = _posts[index];
    if (userId == null) return;
    setState(() {
      _posts[index] = post.copyWith(
        likedByMe: !post.likedByMe,
        likesCount: post.likesCount + (post.likedByMe ? -1 : 1),
      );
    });
    try {
      await ref
          .read(videoRepositoryProvider)
          .toggleLike(
            videoId: post.id,
            userId: userId,
            currentlyLiked: post.likedByMe,
            ownerId: post.ownerId,
          );
    } catch (_) {
      if (!mounted) return;
      setState(() => _posts[index] = post);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Like nahi hua, dobara try karo.')),
      );
    }
  }

  Future<void> _toggleFollow(VideoPost post) async {
    final userId = _userId;
    if (userId == null || userId == post.ownerId) return;
    final wasFollowing = _following.contains(post.ownerId);
    setState(() {
      _following = {..._following};
      if (wasFollowing) {
        _following.remove(post.ownerId);
      } else {
        _following.add(post.ownerId);
      }
    });
    try {
      await ref
          .read(socialRepositoryProvider)
          .toggleFollow(
            userId: userId,
            targetId: post.ownerId,
            currentlyFollowing: wasFollowing,
          );
      ref.invalidate(followingIdsProvider);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _following = {..._following};
        if (wasFollowing) {
          _following.add(post.ownerId);
        } else {
          _following.remove(post.ownerId);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Follow nahi hua, dobara try karo.')),
      );
    }
  }

  void _openComments(int index) {
    showCommentsSheet(
      context,
      video: _posts[index],
      onCountChanged: (delta) {
        if (!mounted) return;
        setState(() {
          final post = _posts[index];
          _posts[index] = post.copyWith(
            commentsCount: (post.commentsCount + delta).clamp(0, 1 << 30),
          );
        });
      },
    );
  }

  /// Feed ka more menu: report video / block user (apni video par nahi).
  Future<void> _openMoreMenu(VideoPost post) async {
    final label = '@${post.username ?? 'loop_user'}';
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Video report karo'),
              onTap: () => Navigator.of(sheetContext).pop('report'),
            ),
            ListTile(
              leading: const Icon(Icons.block),
              title: Text('$label ko block karo'),
              onTap: () => Navigator.of(sheetContext).pop('block'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'report') {
      await showReportSheet(
        context,
        targetType: 'video',
        targetId: post.id,
        targetLabel: '$label ki video',
      );
    } else if (action == 'block') {
      final blocked = await confirmBlockUser(
        context,
        ref,
        targetId: post.ownerId,
        targetLabel: label,
      );
      if (blocked && mounted) {
        setState(() {
          _blocked = {..._blocked, post.ownerId};
          _posts = _posts.where((p) => p.ownerId != post.ownerId).toList();
          if (_currentIndex >= _posts.length) {
            _currentIndex = _posts.isEmpty ? 0 : _posts.length - 1;
          }
        });
        _syncControllers();
      }
    }
  }

  Future<void> _share(VideoPost post) async {
    if (post.isDemo || post.videoUrl.isEmpty) {
      // Demo mein link nahi banta, lekin share count local badh jata hai.
      _bumpShareCount(post);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demo mode mein share link nahi banta.')),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: post.videoUrl));
    _bumpShareCount(post);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Link copy ho gaya')));
  }

  /// Share count UI mein foran +1, backend RPC best-effort
  /// (fail ho to link copy phir bhi ho chuka hota hai).
  void _bumpShareCount(VideoPost post) {
    final i = _posts.indexWhere((p) => p.id == post.id);
    if (i >= 0 && mounted) {
      setState(() {
        _posts[i] = _posts[i].copyWith(sharesCount: _posts[i].sharesCount + 1);
      });
    }
    ref
        .read(videoRepositoryProvider)
        .incrementShareCount(post.id)
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            _MessageState(
              icon: Icons.cloud_off,
              text: _error!,
              buttonLabel: 'Dobara try karo',
              onPressed: _loadFirstPage,
            )
          else if (_posts.isEmpty)
            _MessageState(
              icon: Icons.video_library_outlined,
              text: 'Abhi koi video nahi hai.\nPehli video tum upload karo!',
              buttonLabel: 'Video upload karo',
              onPressed: () => context.go('/create'),
            )
          else
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: _posts.length,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) => _FeedPage(
                post: _posts[index],
                controller: _controllers[index],
                showPauseIcon: index == _currentIndex && _showPauseIcon,
                onTap: _togglePlayPause,
                onLike: () => _toggleLike(index),
                onComment: () => _openComments(index),
                onShare: () => _share(_posts[index]),
                isFollowing: _following.contains(_posts[index].ownerId),
                showFollow: _userId != null && _userId != _posts[index].ownerId,
                onFollow: () => _toggleFollow(_posts[index]),
                onProfile: () => context.push('/user/${_posts[index].ownerId}'),
                onMore: _userId != null && _userId != _posts[index].ownerId
                    ? () => _openMoreMenu(_posts[index])
                    : null,
              ),
            ),
          SafeArea(
            child: Column(
              children: [
                const DemoBanner(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.live_tv, color: Colors.redAccent),
                      tooltip: 'LIVE',
                      onPressed: () => context.push('/live'),
                    ),
                    const Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Following',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(width: 24),
                          Text(
                            'For You',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                              decorationThickness: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      tooltip: 'Feed refresh',
                      onPressed: _loading ? null : _loadFirstPage,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedPage extends StatelessWidget {
  const _FeedPage({
    required this.post,
    required this.controller,
    required this.showPauseIcon,
    required this.onTap,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    required this.isFollowing,
    required this.showFollow,
    required this.onFollow,
    required this.onProfile,
    required this.onMore,
  });

  final VideoPost post;
  final VideoPlayerController? controller;
  final bool showPauseIcon;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final bool isFollowing;
  final bool showFollow;
  final VoidCallback onFollow;
  final VoidCallback onProfile;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (post.isDemo || post.videoUrl.isEmpty)
            const _DemoCard()
          else if (c != null && c.value.isInitialized)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: c.value.size.width,
                height: c.value.size.height,
                child: VideoPlayer(c),
              ),
            )
          else if (c != null && c.value.hasError)
            const ColoredBox(
              color: Color(0xFF16161A),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline, size: 48, color: Colors.white38),
                    SizedBox(height: 8),
                    Text(
                      'Video load nahi hui',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ],
                ),
              ),
            )
          else
            const ColoredBox(
              color: Colors.black,
              child: Center(child: CircularProgressIndicator()),
            ),
          if (showPauseIcon)
            const Center(
              child: Icon(Icons.play_arrow, size: 84, color: Colors.white70),
            ),
          Positioned(
            left: 12,
            right: 84,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: onProfile,
                  child: Text(
                    '@${post.username ?? 'loop_user'}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                    ),
                  ),
                ),
                if (post.caption.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    post.caption,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            right: 10,
            bottom: 20,
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      onTap: onProfile,
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: const Color(0xFF232329),
                        backgroundImage:
                            post.photoUrl != null && post.photoUrl!.isNotEmpty
                            ? NetworkImage(post.photoUrl!)
                            : null,
                        child: post.photoUrl == null || post.photoUrl!.isEmpty
                            ? const Icon(Icons.person, color: Colors.white54)
                            : null,
                      ),
                    ),
                    if (showFollow && !isFollowing)
                      Positioned(
                        bottom: -9,
                        child: GestureDetector(
                          onTap: onFollow,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFF2D55),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.add,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                _ActionButton(
                  icon: Icons.favorite,
                  label: '${post.likesCount}',
                  color: post.likedByMe
                      ? const Color(0xFFFF2D55)
                      : Colors.white,
                  onPressed: onLike,
                ),
                const SizedBox(height: 18),
                _ActionButton(
                  icon: Icons.comment,
                  label: '${post.commentsCount}',
                  onPressed: onComment,
                ),
                const SizedBox(height: 18),
                _ActionButton(
                  icon: Icons.share,
                  label: '${post.sharesCount}',
                  onPressed: onShare,
                ),
                if (onMore != null) ...[
                  const SizedBox(height: 14),
                  IconButton(
                    icon: const Icon(Icons.more_vert, color: Colors.white),
                    tooltip: 'Report / block',
                    onPressed: onMore,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          icon: Icon(icon, size: 36, color: color),
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(blurRadius: 6, color: Colors.black)],
          ),
        ),
      ],
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B1035), Color(0xFF000000)],
        ),
      ),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.play_circle_fill, size: 84, color: Colors.white24),
            SizedBox(height: 12),
            Chip(label: Text('DEMO VIDEO')),
          ],
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.text,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String text;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: Colors.white24),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.white70),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onPressed, child: Text(buttonLabel)),
          ],
        ),
      ),
    );
  }
}
