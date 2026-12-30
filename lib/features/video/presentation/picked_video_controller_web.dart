import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

/// Web par image_picker blob URL deta hai, networkUrl usay chala leta hai.
VideoPlayerController pickedVideoController(XFile file) =>
    VideoPlayerController.networkUrl(Uri.parse(file.path));
