import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../../../core/config/app_config.dart';
import '../domain/video_post.dart';
import 'video_repository.dart';

/// Real backend: Supabase Postgres (`videos`/`likes` tables) + Supabase
/// Storage bucket `loop-videos` (public read; har user sirf apne
/// `{user_id}/` folder mein upload kar sakta hai — policies
/// supabase/schema.sql mein hain).
///
/// Upload HTTP streamed request se hota hai taake asal progress mil sake
/// (storage_client ka uploadBinary progress nahi deta). Endpoint wahi
/// hai jo Supabase Storage API ka hai; R2 par shift ke waqt sirf ye
/// hissa badlega.
class SupabaseVideoRepository implements VideoRepository {
  SupabaseVideoRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String bucket = 'loop-videos';
  static const String _select =
      '*, profiles!videos_owner_id_fkey(username, display_name, photo_url)';

  @override
  Future<List<VideoPost>> fetchFeed({
    required int offset,
    int limit = VideoLimits.feedPageSize,
    String? currentUserId,
  }) async {
    final rows = await _client
        .from('videos')
        .select(_select)
        .eq('status', 'active')
        // Simple ranking: likes zyada = upar, barabar hon to nayi pehle.
        .order('likes_count', ascending: false)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    final posts = rows.map(VideoPost.fromRow).toList();
    return _markLiked(posts, currentUserId);
  }

  @override
  Future<List<VideoPost>> fetchUserVideos(String ownerId) async {
    final rows = await _client
        .from('videos')
        .select(_select)
        .eq('owner_id', ownerId)
        .eq('status', 'active')
        .order('created_at', ascending: false)
        .limit(60);
    return rows.map(VideoPost.fromRow).toList();
  }

  Future<List<VideoPost>> _markLiked(
    List<VideoPost> posts,
    String? currentUserId,
  ) async {
    if (currentUserId == null || posts.isEmpty) return posts;
    final ids = posts.map((p) => p.id).toList();
    final rows = await _client
        .from('likes')
        .select('video_id')
        .eq('user_id', currentUserId)
        .inFilter('video_id', ids);
    final liked = rows.map((r) => r['video_id'] as String).toSet();
    return [
      for (final p in posts)
        liked.contains(p.id) ? p.copyWith(likedByMe: true) : p,
    ];
  }

  @override
  Future<bool> toggleLike({
    required String videoId,
    required String userId,
    required bool currentlyLiked,
    String? ownerId,
  }) async {
    if (currentlyLiked) {
      await _client
          .from('likes')
          .delete()
          .eq('video_id', videoId)
          .eq('user_id', userId);
      return false;
    }
    await _client.from('likes').insert({
      'video_id': videoId,
      'user_id': userId,
    });
    // Owner ko notification (khud ko nahi; fail ho to ignore —
    // like rollback nahi hota, unlike par delete zaroori nahi).
    if (ownerId != null && ownerId != userId) {
      try {
        await _client.from('notifications').insert({
          'user_id': ownerId,
          'from_user_id': userId,
          'type': 'like',
          'video_id': videoId,
        });
      } catch (_) {}
    }
    return true;
  }

  @override
  Future<void> incrementShareCount(String videoId) async {
    await _client.rpc('increment_share_count', params: {'p_video': videoId});
  }

  @override
  Future<void> deleteVideo(VideoPost post) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const VideoFailure('Pehle login karo.');
    if (post.ownerId != user.id) {
      throw const VideoFailure('Sirf apni video delete kar sakte ho.');
    }
    // Pehle row delete karo (RLS owner check karegi); row na mile to
    // samjho video pehle hi gayi / apni nahi thi.
    final deleted = await _client
        .from('videos')
        .delete()
        .eq('id', post.id)
        .eq('owner_id', user.id)
        .select('id');
    if (deleted.isEmpty) {
      throw const VideoFailure('Video delete nahi hui, dobara try karo.');
    }
    // Phir storage files saaf karo (best-effort: fail ho to row to gayi,
    // file orphan reh sakti hai lekin feed mein nahi dikhegi).
    final paths = <String>[
      ?_storagePathOf(post.videoUrl),
      ?_storagePathOf(post.thumbnailUrl),
    ];
    if (paths.isNotEmpty) {
      try {
        await _client.storage.from(bucket).remove(paths);
      } catch (_) {}
    }
  }

  /// Public URL se bucket ke andar ka path nikaalo, warna null.
  String? _storagePathOf(String? url) {
    if (url == null || url.isEmpty) return null;
    const marker = '/object/public/$bucket/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    final path = Uri.decodeComponent(url.substring(i + marker.length));
    return path.isEmpty ? null : path;
  }

  @override
  Future<int> todayUploadCount(String userId) async {
    final now = DateTime.now();
    final startOfDayUtc = DateTime(
      now.year,
      now.month,
      now.day,
    ).toUtc().toIso8601String();
    final rows = await _client
        .from('videos')
        .select('id')
        .eq('owner_id', userId)
        .gte('created_at', startOfDayUtc);
    return rows.length;
  }

  @override
  Future<VideoPost> uploadVideo({
    required String userId,
    required XFile file,
    required String caption,
    int? durationSec,
    void Function(double progress)? onProgress,
  }) async {
    final ext = _extensionOf(file);
    final contentType = _contentTypeOf(ext);
    if (contentType == null) {
      throw const VideoFailure(
        'Sirf MP4, MOV ya WebM video upload ho sakti hai.',
      );
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > VideoLimits.maxSizeBytes) {
      throw const VideoFailure(
        'Video 50MB se bari hai. Chhoti video chuno ya compress karo.',
      );
    }
    if (durationSec != null && durationSec > VideoLimits.maxDurationSec) {
      throw const VideoFailure(
        'Video 60 second se lambi hai. Short video chuno.',
      );
    }

    final path = '$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _uploadWithProgress(
      path: path,
      bytes: bytes,
      contentType: contentType,
      onProgress: onProgress,
    );

    final publicUrl = _client.storage.from(bucket).getPublicUrl(path);
    // Thumbnail best-effort hai: ban jaye to grid mein asal frame dikhega,
    // na bane to gradient placeholder chalega — upload rukna nahi chahiye.
    final thumbnailUrl = await _uploadThumbnail(userId, file);
    try {
      final row = await _client
          .from('videos')
          .insert({
            'owner_id': userId,
            'video_url': publicUrl,
            'thumbnail_url': thumbnailUrl,
            'caption': caption.trim(),
            'duration_sec': durationSec,
            'status': 'active',
          })
          .select(_select)
          .single();
      return VideoPost.fromRow(row);
    } catch (e) {
      // Row na bane to orphan file saaf kar do (free storage bachao).
      await _client.storage.from(bucket).remove([
        path,
        ?_storagePathOf(thumbnailUrl),
      ]);
      throw VideoFailure('Video save nahi hui, dobara try karo. ($e)');
    }
  }

  /// Video ka pehla frame thumbnail bana kar upload karo; koi bhi
  /// masla ho to null (placeholder chalega).
  Future<String?> _uploadThumbnail(String userId, XFile file) async {
    try {
      final bytes = await VideoThumbnail.thumbnailData(
        video: file.path,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 360,
        quality: 70,
      );
      if (bytes == null || bytes.isEmpty) return null;
      final thumbPath =
          '$userId/thumb-${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _client.storage
          .from(bucket)
          .uploadBinary(
            thumbPath,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      return _client.storage.from(bucket).getPublicUrl(thumbPath);
    } catch (_) {
      return null;
    }
  }

  Future<void> _uploadWithProgress({
    required String path,
    required List<int> bytes,
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw const VideoFailure('Pehle login karo, phir upload karo.');
    }
    final uri = Uri.parse(
      '${AppConfig.supabaseUrl}/storage/v1/object/$bucket/$path',
    );
    final request = http.StreamedRequest('POST', uri)
      ..headers['apikey'] = AppConfig.supabaseAnonKey
      ..headers['Authorization'] = 'Bearer ${session.accessToken}'
      ..headers['Content-Type'] = contentType
      ..headers['x-upsert'] = 'false'
      ..contentLength = bytes.length;

    const chunkSize = 256 * 1024;
    var sent = 0;
    final sendFuture = () async {
      while (sent < bytes.length) {
        final end = (sent + chunkSize).clamp(0, bytes.length);
        request.sink.add(bytes.sublist(sent, end));
        sent = end;
        onProgress?.call(sent / bytes.length);
        // UI ko progress dikhane ka mauqa do.
        await Future<void>.delayed(Duration.zero);
      }
      await request.sink.close();
    }();

    final response = await request.send();
    await sendFuture;
    final body = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = body;
      try {
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        detail = (decoded['message'] ?? decoded['error'] ?? body).toString();
      } catch (_) {
        // Body JSON nahi thi; waisa hi dikha do.
      }
      throw VideoFailure('Upload fail ho gaya: $detail');
    }
    onProgress?.call(1);
  }

  String _extensionOf(XFile file) {
    final name = file.name.toLowerCase();
    final dot = name.lastIndexOf('.');
    if (dot >= 0 && dot < name.length - 1) return name.substring(dot + 1);
    return switch (file.mimeType) {
      'video/quicktime' => 'mov',
      'video/webm' => 'webm',
      _ => 'mp4',
    };
  }

  String? _contentTypeOf(String ext) => switch (ext) {
    'mp4' || 'm4v' => 'video/mp4',
    'mov' => 'video/quicktime',
    'webm' => 'video/webm',
    _ => null,
  };
}
