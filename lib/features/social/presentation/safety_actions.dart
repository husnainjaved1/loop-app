import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_providers.dart';
import '../domain/social_models.dart';
import 'social_providers.dart';

/// Hafta 6 safety UI: report sheet + block/unblock confirm.
/// Feed, profile aur settings teeno yahi istemal karte hain.

const List<String> reportReasons = [
  'Spam hai',
  'Ghalat / na-munasib content',
  'Harassment — tang kar raha hai',
  'Doosri wajah',
];

/// Report sheet kholo. [targetType] 'video' ya 'user'.
/// Report bhej di jaye to true wapas aata hai.
Future<bool> showReportSheet(
  BuildContext context, {
  required String targetType,
  required String targetId,
  required String targetLabel,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(
      targetType: targetType,
      targetId: targetId,
      targetLabel: targetLabel,
    ),
  );
  return sent ?? false;
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({
    required this.targetType,
    required this.targetId,
    required this.targetLabel,
  });

  final String targetType;
  final String targetId;
  final String targetLabel;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String _reason = reportReasons.first;
  final _detail = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final me = ref.read(authStateProvider).value;
    if (me == null || _sending) return;
    setState(() => _sending = true);
    final detail = _detail.text.trim();
    try {
      await ref
          .read(socialRepositoryProvider)
          .submitReport(
            reporterId: me.uid,
            targetType: widget.targetType,
            targetId: widget.targetId,
            reason: detail.isEmpty ? _reason : '$_reason — $detail',
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report bhej di gayi. Shukriya, hum check karenge.'),
        ),
      );
    } on SafetyFailure catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report nahi gayi, dobara try karo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Report karo — ${widget.targetLabel}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Wajah chuno. Report sirf hamari team ko jati hai, '
                'doosray user ko pata nahi chalta.',
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 12),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (v) => setState(() => _reason = v ?? _reason),
                child: Column(
                  children: [
                    for (final reason in reportReasons)
                      RadioListTile<String>(
                        value: reason,
                        title: Text(reason),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _detail,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Mazeed tafseel (optional)',
                  filled: true,
                  fillColor: const Color(0xFF232329),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _sending ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: _sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Report bhejo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Block confirm dialog + action. Block ho jaye to true.
/// Providers invalidate ho jate hain taake feed/profile refresh hon.
Future<bool> confirmBlockUser(
  BuildContext context,
  WidgetRef ref, {
  required String targetId,
  required String targetLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('$targetLabel ko block karo?'),
      content: const Text(
        'Block karne ke baad is user ki videos tumhein nazar nahi '
        'aayengi aur tum isay message nahi bhej sakoge. '
        'Baad mein settings se unblock kar sakte ho.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Block karo'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final me = ref.read(authStateProvider).value;
  if (me == null) return false;
  try {
    await ref
        .read(socialRepositoryProvider)
        .blockUser(userId: me.uid, targetId: targetId);
    ref.invalidate(blockedIdsProvider);
    ref.invalidate(blockedUsersProvider);
    ref.invalidate(followingIdsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$targetLabel block ho gaya.')));
    }
    return true;
  } on SafetyFailure catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
    return false;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Block nahi hua, dobara try karo.')),
      );
    }
    return false;
  }
}

/// Unblock action (confirm nahi mangta). Ho jaye to true.
Future<bool> unblockUser(
  BuildContext context,
  WidgetRef ref, {
  required String targetId,
  required String targetLabel,
}) async {
  final me = ref.read(authStateProvider).value;
  if (me == null) return false;
  try {
    await ref
        .read(socialRepositoryProvider)
        .unblockUser(userId: me.uid, targetId: targetId);
    ref.invalidate(blockedIdsProvider);
    ref.invalidate(blockedUsersProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$targetLabel unblock ho gaya.')));
    }
    return true;
  } on SafetyFailure catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
    return false;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unblock nahi hua, dobara try karo.')),
      );
    }
    return false;
  }
}
