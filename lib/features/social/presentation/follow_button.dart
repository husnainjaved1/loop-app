import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_providers.dart';
import 'social_providers.dart';

/// Follow / Following button — optimistic update, fail par rollback.
/// [onChanged] se parent apna state (followers count waghera) sync kar
/// sakta hai.
class FollowButton extends ConsumerStatefulWidget {
  const FollowButton({
    super.key,
    required this.targetId,
    required this.initiallyFollowing,
    this.onChanged,
  });

  final String targetId;
  final bool initiallyFollowing;
  final void Function(bool following)? onChanged;

  @override
  ConsumerState<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<FollowButton> {
  late bool _following = widget.initiallyFollowing;
  bool _busy = false;

  @override
  void didUpdateWidget(FollowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initiallyFollowing != widget.initiallyFollowing && !_busy) {
      _following = widget.initiallyFollowing;
    }
  }

  Future<void> _toggle() async {
    final me = ref.read(authStateProvider).value;
    if (me == null || me.uid == widget.targetId || _busy) return;
    final previous = _following;
    setState(() {
      _following = !previous;
      _busy = true;
    });
    widget.onChanged?.call(_following);
    try {
      final result = await ref
          .read(socialRepositoryProvider)
          .toggleFollow(
            userId: me.uid,
            targetId: widget.targetId,
            currentlyFollowing: previous,
          );
      if (!mounted) return;
      setState(() {
        _following = result;
        _busy = false;
      });
      widget.onChanged?.call(result);
      ref.invalidate(followingIdsProvider);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _following = previous;
        _busy = false;
      });
      widget.onChanged?.call(previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Follow nahi hua, dobara try karo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authStateProvider).value;
    if (me == null || me.uid == widget.targetId) {
      return const SizedBox.shrink();
    }
    if (_following) {
      return OutlinedButton(
        onPressed: _busy ? null : _toggle,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: const Text('Following'),
      );
    }
    return FilledButton(
      onPressed: _busy ? null : _toggle,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        backgroundColor: const Color(0xFFFF2D55),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: const Text('Follow'),
    );
  }
}
