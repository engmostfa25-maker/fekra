export 'platform_audio_reader_unsupported.dart'
    if (dart.library.ffi) 'platform_audio_reader_native.dart'
    if (dart.library.js_interop) 'platform_audio_reader_web.dart'
    if (dart.library.html) 'platform_audio_reader_web.dart';
