import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;
import '../../constants/app_colors.dart';
import '../../services/offline_access_tracker.dart';

int _webViewCounter = 0;

String _nextViewId(String prefix) => '$prefix-${_webViewCounter++}';

Widget buildPlatformVideo(String url) {
  return buildPlatformVideoPlayer(
    url: url,
    fileName: 'Video',
  );
}

Widget buildPlatformVideoPlayer({
  required String url,
  required String fileName,
  String? fileId,
  bool isMini = false,
  Duration initialPosition = Duration.zero,
  bool autoPlay = false,
  Function(Duration position)? onPositionChanged,
  Function(bool isPlaying)? onPlayingChanged,
  Function(Duration duration)? onDurationChanged,
}) {
  return _WebVideoPlayer(
    url: url,
    fileName: fileName,
    fileId: fileId,
    isMini: isMini,
    initialPosition: initialPosition,
    autoPlay: autoPlay,
    onPositionChanged: onPositionChanged,
    onPlayingChanged: onPlayingChanged,
    onDurationChanged: onDurationChanged,
  );
}

Widget buildPlatformPdf(String url) {
  return _WebPdfViewer(url: url);
}

Widget buildPlatformAudio(String url) {
  return buildPlatformAudioPlayer(
    url: url,
    fileName: 'Audio',
  );
}

Widget buildPlatformAudioPlayer({
  required String url,
  required String fileName,
  String? fileId,
  bool isMini = false,
  Duration initialPosition = Duration.zero,
  bool autoPlay = false,
  Function(Duration position)? onPositionChanged,
  Function(bool isPlaying)? onPlayingChanged,
  Function(Duration duration)? onDurationChanged,
}) {
  return _WebAudioPlayer(
    url: url,
    fileName: fileName,
    fileId: fileId,
    isMini: isMini,
    initialPosition: initialPosition,
    autoPlay: autoPlay,
    onPositionChanged: onPositionChanged,
    onPlayingChanged: onPlayingChanged,
    onDurationChanged: onDurationChanged,
  );
}

Widget buildPlatformImage(String url) {
  return _WebImageViewer(url: url);
}

Duration _safeMediaDuration(num seconds) {
  if (!seconds.isFinite || seconds <= 0) return Duration.zero;
  return Duration(milliseconds: (seconds * 1000).round());
}

String _formatMediaDuration(Duration duration, Duration totalDuration) {
  final hasHours = totalDuration.inHours > 0;
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  final seconds = twoDigits(duration.inSeconds.remainder(60));
  final minutes = twoDigits(duration.inMinutes.remainder(60));
  if (hasHours) {
    return '${duration.inHours}:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}

/// Tracks cumulative playback duration for web media elements via [OfflineAccessTracker].
class _WebMediaAnalytics {
  final String? fileId;
  final String fileName;
  final String label;

  Timer? _timer;
  DateTime? _lastPlayStart;
  int _sessionSeconds = 0;

  _WebMediaAnalytics({
    required this.fileId,
    required this.fileName,
    required this.label,
  });

  void onPlayStarted(Duration Function() getTotalDuration, bool Function() isMounted) {
    _lastPlayStart ??= DateTime.now();
    if (fileId == null) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (isMounted()) {
        flush(getTotalDuration(), isMounted());
      }
    });
  }

  void onPaused(Duration totalDuration, bool isMounted) {
    flush(totalDuration, isMounted);
    _lastPlayStart = null;
    _timer?.cancel();
    _timer = null;
  }

  void flush(Duration totalDuration, bool isMounted) {
    if (_lastPlayStart == null) return;
    final diffSeconds = (DateTime.now().difference(_lastPlayStart!).inMilliseconds / 1000).round();
    if (diffSeconds <= 0) return;

    _sessionSeconds += diffSeconds;
    _lastPlayStart = DateTime.now();
    debugPrint('[ANALYTICS_DEBUG] $label flush: +$diffSeconds sec. Total session: $_sessionSeconds sec');

    if (fileId != null && isMounted) {
      OfflineAccessTracker.trackAccess(
        fileId!,
        fileName: fileName,
        incrementOpen: false,
        viewDurationIncrement: _sessionSeconds,
        mediaDuration: totalDuration.inSeconds,
      );
    }
  }

  void dispose(Duration totalDuration, bool isMounted) {
    flush(totalDuration, isMounted);
    _lastPlayStart = null;
    _timer?.cancel();
    _timer = null;
  }
}

/// Renders cross-origin and presigned images via an HTML <img> element so
/// browser image display works even when storage buckets lack CORS headers.
class _WebImageViewer extends StatefulWidget {
  final String url;

  const _WebImageViewer({required this.url});

  @override
  State<_WebImageViewer> createState() => _WebImageViewerState();
}

class _WebImageViewerState extends State<_WebImageViewer> {
  late String _viewType;
  web.HTMLImageElement? _imgElement;
  StreamSubscription<web.Event>? _loadSub;
  StreamSubscription<web.Event>? _errorSub;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initImage();
  }

  @override
  void didUpdateWidget(covariant _WebImageViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _initImage();
    }
  }

  void _cleanup() {
    _loadSub?.cancel();
    _errorSub?.cancel();
    _loadSub = null;
    _errorSub = null;
    if (_imgElement != null) {
      _imgElement!.src = '';
      _imgElement = null;
    }
  }

  void _initImage() {
    _cleanup();
    _isLoading = true;
    _hasError = false;
    _viewType = _nextViewId('msnlp-web-img');

    final img = web.HTMLImageElement()
      ..alt = 'Image preview'
      ..style.maxWidth = '100%'
      ..style.maxHeight = '100%'
      ..style.width = 'auto'
      ..style.height = 'auto'
      ..style.objectFit = 'contain'
      ..style.display = 'block'
      ..style.userSelect = 'none';

    final container = web.HTMLDivElement()
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.display = 'flex'
      ..style.alignItems = 'center'
      ..style.justifyContent = 'center'
      ..style.backgroundColor = '#000000'
      ..style.overflow = 'hidden';
    container.append(img);

    _loadSub = img.onLoad.listen((_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = false;
        });
      }
    });

    _errorSub = img.onError.listen((_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    });

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => container,
    );

    _imgElement = img;
    img.src = widget.url;

    if (img.complete && img.naturalWidth > 0) {
      _isLoading = false;
      _hasError = false;
    }
  }

  @override
  void dispose() {
    _cleanup();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              const Text(
                'Failed to load image',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(_initImage),
                icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
                label: const Text('Retry', style: TextStyle(color: AppColors.primary)),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned.fill(
            child: HtmlElementView(
              key: ValueKey(_viewType),
              viewType: _viewType,
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white70),
              ),
            ),
        ],
      ),
    );
  }
}

/// Renders PDFs inside an <iframe> so browser native PDF viewing works for
/// both CORS-enabled and presigned R2 URLs directly inside the app.
class _WebPdfViewer extends StatefulWidget {
  final String url;

  const _WebPdfViewer({required this.url});

  @override
  State<_WebPdfViewer> createState() => _WebPdfViewerState();
}

class _WebPdfViewerState extends State<_WebPdfViewer> {
  late String _viewType;
  web.HTMLIFrameElement? _iframe;
  StreamSubscription<web.Event>? _loadSub;
  StreamSubscription<web.Event>? _errorSub;
  Timer? _loadingFallbackTimer;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initPdf();
  }

  @override
  void didUpdateWidget(covariant _WebPdfViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _initPdf();
    }
  }

  void _cleanup() {
    _loadingFallbackTimer?.cancel();
    _loadingFallbackTimer = null;
    _loadSub?.cancel();
    _errorSub?.cancel();
    _loadSub = null;
    _errorSub = null;
    if (_iframe != null) {
      _iframe!.src = 'about:blank';
      _iframe = null;
    }
  }

  void _initPdf() {
    _cleanup();
    _isLoading = true;
    _hasError = false;
    _viewType = _nextViewId('msnlp-web-pdf');

    final iframe = web.HTMLIFrameElement()
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.border = 'none'
      ..style.backgroundColor = '#121212'
      ..allow = 'fullscreen';

    _loadSub = iframe.onLoad.listen((_) {
      _loadingFallbackTimer?.cancel();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    });

    _errorSub = iframe.onError.listen((_) {
      _loadingFallbackTimer?.cancel();
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    });

    // Some embedded PDF viewers stream progressively without firing iframe onload quickly;
    // hide the non-blocking progress bar after a short grace period.
    _loadingFallbackTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isLoading) {
        setState(() {
          _isLoading = false;
        });
      }
    });

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => iframe,
    );

    _iframe = iframe;
    iframe.src = widget.url;
  }

  @override
  void dispose() {
    _cleanup();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: Colors.grey[900],
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.picture_as_pdf_rounded, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              const Text(
                'Failed to load PDF. Please try again.',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(_initPdf),
                icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
                label: const Text('Retry', style: TextStyle(color: AppColors.primary)),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned.fill(
            child: HtmlElementView(
              key: ValueKey(_viewType),
              viewType: _viewType,
            ),
          ),
          if (_isLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                minHeight: 3,
                color: AppColors.primary,
                backgroundColor: Colors.black26,
              ),
            ),
        ],
      ),
    );
  }
}

/// Web video player backed by HTMLVideoElement with persistent header bar so
/// navigation controls are never trapped behind platform view pointer events.
class _WebVideoPlayer extends StatefulWidget {
  final String url;
  final String fileName;
  final String? fileId;
  final bool isMini;
  final Duration initialPosition;
  final bool autoPlay;
  final Function(Duration position)? onPositionChanged;
  final Function(bool isPlaying)? onPlayingChanged;
  final Function(Duration duration)? onDurationChanged;

  const _WebVideoPlayer({
    required this.url,
    required this.fileName,
    this.fileId,
    this.isMini = false,
    this.initialPosition = Duration.zero,
    this.autoPlay = false,
    this.onPositionChanged,
    this.onPlayingChanged,
    this.onDurationChanged,
  });

  @override
  State<_WebVideoPlayer> createState() => _WebVideoPlayerState();
}

class _WebVideoPlayerState extends State<_WebVideoPlayer> {
  late String _viewType;
  web.HTMLVideoElement? _video;
  final List<StreamSubscription<web.Event>> _subs = [];
  late _WebMediaAnalytics _analytics;

  bool _isLoading = true;
  bool _hasError = false;
  bool _isPlaying = false;
  bool _didAttemptAutoPlay = false;
  bool _didSeekInitial = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _analytics = _WebMediaAnalytics(
      fileId: widget.fileId,
      fileName: widget.fileName,
      label: 'WebVideo',
    );
    _initVideo();
  }

  @override
  void didUpdateWidget(covariant _WebVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _analytics.dispose(_duration, mounted);
      _analytics = _WebMediaAnalytics(
        fileId: widget.fileId,
        fileName: widget.fileName,
        label: 'WebVideo',
      );
      _initVideo();
    }
  }

  void _cleanupVideo() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    final v = _video;
    if (v != null) {
      v.pause();
      v.removeAttribute('src');
      v.load();
      _video = null;
    }
  }

  void _initVideo() {
    _cleanupVideo();
    _isLoading = true;
    _hasError = false;
    _isPlaying = false;
    _didAttemptAutoPlay = false;
    _didSeekInitial = false;
    _position = widget.initialPosition;
    _duration = Duration.zero;
    _viewType = _nextViewId('msnlp-web-video');

    final video = web.HTMLVideoElement()
      ..controls = true
      ..playsInline = true
      ..preload = 'metadata'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'contain'
      ..style.backgroundColor = '#000000'
      ..style.outline = 'none';

    _subs.add(
      video.onLoadedMetadata.listen((_) {
        if (!mounted) return;
        final dur = _safeMediaDuration(video.duration);
        setState(() {
          _duration = dur;
          _isLoading = false;
        });
        if (dur > Duration.zero) {
          widget.onDurationChanged?.call(dur);
        }
        if (widget.initialPosition > Duration.zero && !_didSeekInitial) {
          _didSeekInitial = true;
          video.currentTime = widget.initialPosition.inMilliseconds / 1000.0;
        }
      }),
    );

    _subs.add(
      video.onDurationChange.listen((_) {
        if (!mounted) return;
        final dur = _safeMediaDuration(video.duration);
        if (dur != _duration) {
          setState(() {
            _duration = dur;
          });
          if (dur > Duration.zero) {
            widget.onDurationChanged?.call(dur);
          }
        }
      }),
    );

    void handleReady(web.Event _) {
      if (!mounted) return;
      if (_isLoading) {
        setState(() {
          _isLoading = false;
        });
      }
      if (widget.autoPlay && !_didAttemptAutoPlay) {
        _didAttemptAutoPlay = true;
        // Catch browser autoplay policy rejections silently so the native controls remain usable.
        video.play().toDart.then((_) {}, onError: (_) {});
      }
    }

    _subs.add(video.onLoadedData.listen(handleReady));
    _subs.add(video.onCanPlay.listen(handleReady));

    _subs.add(
      video.onPlay.listen((_) {
        if (!mounted) return;
        setState(() {
          _isPlaying = true;
          _isLoading = false;
        });
        widget.onPlayingChanged?.call(true);
        _analytics.onPlayStarted(() => _duration, () => mounted);
      }),
    );

    void handlePauseOrEnd(web.Event _) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
      });
      widget.onPlayingChanged?.call(false);
      _analytics.onPaused(_duration, mounted);
    }

    _subs.add(video.onPause.listen(handlePauseOrEnd));
    _subs.add(video.onEnded.listen(handlePauseOrEnd));

    _subs.add(
      video.onTimeUpdate.listen((_) {
        if (!mounted) return;
        final pos = _safeMediaDuration(video.currentTime);
        _position = pos;
        widget.onPositionChanged?.call(pos);
      }),
    );

    _subs.add(
      video.onError.listen((_) {
        if (!mounted) return;
        _analytics.onPaused(_duration, mounted);
        setState(() {
          _isLoading = false;
          _isPlaying = false;
          _hasError = true;
        });
      }),
    );

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => video,
    );

    _video = video;
    video.src = widget.url;
    video.load();
  }

  @override
  void dispose() {
    _analytics.dispose(_duration, mounted);
    _cleanupVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final playerContent = _hasError
        ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 40),
                const SizedBox(height: 12),
                const Text(
                  'Failed to stream video',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(_initVideo),
                  child: Text(
                    'Retry Connection',
                    style: TextStyle(color: theme.colorScheme.primary),
                  ),
                ),
              ],
            ),
          )
        : Stack(
            children: [
              Positioned.fill(
                child: HtmlElementView(
                  key: ValueKey(_viewType),
                  viewType: _viewType,
                ),
              ),
              if (_isLoading)
                Container(
                  color: Colors.black,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Connecting to video stream...',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );

    if (widget.isMini) {
      return Container(
        color: Colors.black,
        width: double.infinity,
        height: double.infinity,
        child: playerContent,
      );
    }

    return Container(
      color: Colors.black,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                    onPressed: () {
                      Navigator.pop(context, {
                        'position': _position,
                        'isPlaying': _isPlaying,
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.fileName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: playerContent),
        ],
      ),
    );
  }
}

/// Web audio player backed by HTMLAudioElement with the app's vinyl UI.
class _WebAudioPlayer extends StatefulWidget {
  final String url;
  final String fileName;
  final String? fileId;
  final bool isMini;
  final Duration initialPosition;
  final bool autoPlay;
  final Function(Duration position)? onPositionChanged;
  final Function(bool isPlaying)? onPlayingChanged;
  final Function(Duration duration)? onDurationChanged;

  const _WebAudioPlayer({
    required this.url,
    required this.fileName,
    this.fileId,
    this.isMini = false,
    this.initialPosition = Duration.zero,
    this.autoPlay = false,
    this.onPositionChanged,
    this.onPlayingChanged,
    this.onDurationChanged,
  });

  @override
  State<_WebAudioPlayer> createState() => _WebAudioPlayerState();
}

class _WebAudioPlayerState extends State<_WebAudioPlayer> with SingleTickerProviderStateMixin {
  late String _viewType;
  late AnimationController _rotationController;
  web.HTMLAudioElement? _audio;
  final List<StreamSubscription<web.Event>> _subs = [];
  late _WebMediaAnalytics _analytics;

  bool _isInitialized = false;
  bool _hasError = false;
  bool _isPlaying = false;
  bool _didAttemptAutoPlay = false;
  bool _didSeekInitial = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _analytics = _WebMediaAnalytics(
      fileId: widget.fileId,
      fileName: widget.fileName,
      label: 'WebAudio',
    );
    _initAudio();
  }

  @override
  void didUpdateWidget(covariant _WebAudioPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _analytics.dispose(_duration, mounted);
      _analytics = _WebMediaAnalytics(
        fileId: widget.fileId,
        fileName: widget.fileName,
        label: 'WebAudio',
      );
      _initAudio();
    }
  }

  void _cleanupAudio() {
    _rotationController.stop();
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    final a = _audio;
    if (a != null) {
      a.pause();
      a.removeAttribute('src');
      a.load();
      _audio = null;
    }
  }

  void _initAudio() {
    _cleanupAudio();
    _isInitialized = false;
    _hasError = false;
    _isPlaying = false;
    _didAttemptAutoPlay = false;
    _didSeekInitial = false;
    _position = widget.initialPosition;
    _duration = Duration.zero;
    _viewType = _nextViewId('msnlp-web-audio');

    final audio = web.HTMLAudioElement()
      ..controls = false
      ..preload = 'auto'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.display = 'none';

    void markReady() {
      if (!mounted) return;
      final dur = _safeMediaDuration(audio.duration);
      setState(() {
        if (dur > Duration.zero) {
          _duration = dur;
        }
        _isInitialized = true;
      });
      if (dur > Duration.zero) {
        widget.onDurationChanged?.call(dur);
      }
      if (widget.initialPosition > Duration.zero && !_didSeekInitial) {
        _didSeekInitial = true;
        audio.currentTime = widget.initialPosition.inMilliseconds / 1000.0;
      }
      if (widget.autoPlay && !_didAttemptAutoPlay) {
        _didAttemptAutoPlay = true;
        // Catch browser autoplay rejections silently so the Play button remains ready.
        audio.play().toDart.then((_) {}, onError: (_) {});
      }
    }

    _subs.add(audio.onLoadedMetadata.listen((_) => markReady()));
    _subs.add(audio.onCanPlay.listen((_) => markReady()));

    _subs.add(
      audio.onDurationChange.listen((_) {
        if (!mounted) return;
        final dur = _safeMediaDuration(audio.duration);
        if (dur > Duration.zero && dur != _duration) {
          setState(() {
            _duration = dur;
          });
          widget.onDurationChanged?.call(dur);
        }
      }),
    );

    _subs.add(
      audio.onTimeUpdate.listen((_) {
        if (!mounted) return;
        final pos = _safeMediaDuration(audio.currentTime);
        setState(() {
          _position = pos;
        });
        widget.onPositionChanged?.call(pos);
      }),
    );

    _subs.add(
      audio.onPlay.listen((_) {
        if (!mounted) return;
        if (!_rotationController.isAnimating) {
          _rotationController.repeat();
        }
        setState(() {
          _isPlaying = true;
          _isInitialized = true;
        });
        widget.onPlayingChanged?.call(true);
        _analytics.onPlayStarted(() => _duration, () => mounted);
      }),
    );

    void handlePauseOrEnd(web.Event _) {
      if (!mounted) return;
      if (_rotationController.isAnimating) {
        _rotationController.stop();
      }
      setState(() {
        _isPlaying = false;
      });
      widget.onPlayingChanged?.call(false);
      _analytics.onPaused(_duration, mounted);
    }

    _subs.add(audio.onPause.listen(handlePauseOrEnd));
    _subs.add(audio.onEnded.listen(handlePauseOrEnd));

    _subs.add(
      audio.onError.listen((_) {
        if (!mounted) return;
        _rotationController.stop();
        _analytics.onPaused(_duration, mounted);
        setState(() {
          _isInitialized = false;
          _isPlaying = false;
          _hasError = true;
        });
      }),
    );

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => audio,
    );

    _audio = audio;
    audio.src = widget.url;
    audio.load();
  }

  void _togglePlay() {
    final audio = _audio;
    if (audio == null) return;
    if (_isPlaying) {
      audio.pause();
    } else {
      audio.play().toDart.then((_) {}, onError: (_) {});
    }
  }

  void _seekTo(Duration target) {
    final audio = _audio;
    if (audio == null) return;
    var clamped = target;
    if (clamped < Duration.zero) {
      clamped = Duration.zero;
    } else if (_duration > Duration.zero && clamped > _duration) {
      clamped = _duration;
    }
    audio.currentTime = clamped.inMilliseconds / 1000.0;
    setState(() {
      _position = clamped;
    });
  }

  @override
  void dispose() {
    _analytics.dispose(_duration, mounted);
    _cleanupAudio();
    _rotationController.dispose();
    super.dispose();
  }

  Widget _buildAudioMount() {
    return IgnorePointer(
      child: HtmlElementView(
        key: ValueKey(_viewType),
        viewType: _viewType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: 1,
            height: 1,
            child: _buildAudioMount(),
          ),
          Positioned.fill(child: _buildAudioContent(context)),
        ],
      ),
    );
  }

  Widget _buildAudioContent(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_hasError) {
      return Stack(
        children: [
          if (!widget.isMini)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 40),
                const SizedBox(height: 12),
                Text(
                  'Failed to stream audio track',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: widget.isMini ? null : Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(_initAudio),
                  child: Text(
                    'Retry Connection',
                    style: TextStyle(color: theme.colorScheme.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (!_isInitialized) {
      return Stack(
        children: [
          if (!widget.isMini)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Connecting to stream...',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    if (widget.isMini) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                RotationTransition(
                  turns: _rotationController,
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? Colors.black87 : Colors.grey.shade900,
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(alpha: 0.15),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.secondary],
                          ),
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.fileName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isPlaying ? 'Now Playing...' : 'Paused',
                        style: TextStyle(
                          color: _isPlaying ? theme.colorScheme.primary : Colors.grey,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    _isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                    color: theme.colorScheme.primary,
                    size: 38,
                  ),
                  onPressed: _togglePlay,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  _formatMediaDuration(_position, _duration),
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: theme.colorScheme.primary,
                      inactiveTrackColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      thumbColor: theme.colorScheme.primary,
                      trackHeight: 3.0,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12.0),
                    ),
                    child: Slider(
                      value: posMs,
                      max: maxMs,
                      onChanged: _duration > Duration.zero
                          ? (val) => _seekTo(Duration(milliseconds: val.toInt()))
                          : null,
                    ),
                  ),
                ),
                Text(
                  _formatMediaDuration(_duration, _duration),
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      color: Colors.black,
      width: double.infinity,
      height: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Container(
              color: isDark ? Colors.black45 : Colors.white12,
            ),
          ),
          Center(
            child: RotationTransition(
              turns: _rotationController,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.black87 : Colors.grey.shade900,
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.2),
                      blurRadius: 36,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white12, width: 2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.secondary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: Colors.white,
                          size: 64,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                      onPressed: () {
                        Navigator.pop(context, {
                          'position': _position,
                          'isPlaying': _isPlaying,
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.fileName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 32,
            left: 20,
            right: 20,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: theme.colorScheme.primary,
                      inactiveTrackColor: Colors.white30,
                      thumbColor: theme.colorScheme.primary,
                      trackHeight: 4.0,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8.0),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16.0),
                    ),
                    child: Slider(
                      value: posMs,
                      max: maxMs,
                      onChanged: _duration > Duration.zero
                          ? (val) => _seekTo(Duration(milliseconds: val.toInt()))
                          : null,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatMediaDuration(_position, _duration),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _formatMediaDuration(_duration, _duration),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.replay_10_rounded, size: 30, color: Colors.white),
                        onPressed: () => _seekTo(_position - const Duration(seconds: 10)),
                      ),
                      const SizedBox(width: 32),
                      Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.secondary],
                          ),
                        ),
                        child: IconButton(
                          icon: Icon(
                            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                          onPressed: _togglePlay,
                        ),
                      ),
                      const SizedBox(width: 32),
                      IconButton(
                        icon: const Icon(Icons.forward_10_rounded, size: 30, color: Colors.white),
                        onPressed: () => _seekTo(_position + const Duration(seconds: 10)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
