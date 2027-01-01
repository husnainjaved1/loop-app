import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/video_post.dart';

/// Share text: caption (ho to) + video link.
String shareTextFor(VideoPost post) {
  final caption = post.caption.trim();
  if (caption.isEmpty) return post.videoUrl;
  return '$caption\n${post.videoUrl}';
}

/// Native share sheet se video share karo (caption + link).
/// Jahan share sheet na ho / fail ho jaye, wahan purana clipboard
/// fallback: link copy + "Link copy ho gaya" message.
///
/// Wapas true matlab share asal mein hua (sheet se action chuna ya
/// link copy hua) — caller tabhi share count badhata hai. User sheet
/// band kar de (dismissed) to false, count nahi badhta.
Future<bool> shareVideoPost(BuildContext context, VideoPost post) async {
  if (post.isDemo || post.videoUrl.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Demo mode mein share link nahi banta.')),
    );
    return false;
  }
  try {
    final result = await SharePlus.instance.share(
      ShareParams(text: shareTextFor(post), subject: 'Loop video'),
    );
    if (result.status == ShareResultStatus.dismissed) return false;
    if (result.status == ShareResultStatus.success) return true;
    // unavailable: neeche clipboard fallback chalega.
  } catch (_) {
    // Share sheet fail — clipboard fallback.
  }
  await Clipboard.setData(ClipboardData(text: post.videoUrl));
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Link copy ho gaya')));
  }
  return true;
}
