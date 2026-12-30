import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'picked_video_controller_stub.dart'
    if (dart.library.io) 'picked_video_controller_io.dart'
    if (dart.library.js_interop) 'picked_video_controller_web.dart'
    as impl;

/// Gallery se chuni hui video ka preview controller.
/// Mobile par file path, web par blob URL — platform ke hisaab se.
VideoPlayerController pickedVideoController(XFile file) =>
    impl.pickedVideoController(file);
