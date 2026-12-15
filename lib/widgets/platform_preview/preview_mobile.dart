import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';

Widget buildPlatformVideo(String url) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.video_library_rounded, size: 48, color: Colors.grey),
        const SizedBox(height: 12),
        const Text('Video Player Placeholder'),
        const SizedBox(height: 8),
        Text(url, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    ),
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
  return buildPlatformVideo(url);
}

Widget buildPlatformPdf(String url) {
  final isNetwork = url.startsWith('http://') || url.startsWith('https://');
  return NativePdfViewer(url: url, isNetwork: isNetwork);
}

Widget buildPlatformAudio(String url) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.audiotrack_rounded, size: 48, color: Colors.grey),
        const SizedBox(height: 12),
        const Text('Audio Player Placeholder'),
        const SizedBox(height: 8),
        Text(url, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    ),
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
  return buildPlatformAudio(url);
}

Widget buildPlatformImage(String url) {
  final isNetwork = url.startsWith('http://') || url.startsWith('https://');
  final imageWidget = isNetwork
      ? Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(child: CircularProgressIndicator());
          },
          errorBuilder: (context, error, stackTrace) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Failed to load image', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          },
        )
      : Image.file(
          File(url),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Failed to load offline image', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          },
        );

  return InteractiveViewer(
    minScale: 0.5,
    maxScale: 4.0,
    child: Center(child: imageWidget),
  );
}

/// Unified PDF viewer for both online (downloads then renders) and offline local files.
/// Always uses pdfx with vertical scrolling - consistent UI for all PDFs.
class NativePdfViewer extends StatefulWidget {
  final String url;
  final bool isNetwork;
  const NativePdfViewer({super.key, required this.url, required this.isNetwork});

  @override
  State<NativePdfViewer> createState() => _NativePdfViewerState();
}

class _NativePdfViewerState extends State<NativePdfViewer> {
  PdfController? _pdfController;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initPdf();
  }

  Future<void> _initPdf() async {
    _pdfController?.dispose();
    _pdfController = null;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final docFuture = widget.isNetwork
          ? PdfDocument.openData(_fetchNetworkBytes(widget.url))
          : PdfDocument.openFile(widget.url);
      final controller = PdfController(document: docFuture);
      if (mounted) {
        setState(() {
          _pdfController = controller;
          _isLoading = false;
        });
      } else {
        controller.dispose();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load PDF. Please try again.';
        });
      }
    }
  }

  Future<Uint8List> _fetchNetworkBytes(String url) async {
    final httpClient = HttpClient();
    try {
      final request = await httpClient.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode} while fetching PDF');
      }
      final bytes = await response.fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
      return Uint8List.fromList(bytes);
    } finally {
      httpClient.close();
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  Widget _buildErrorWidget() {
    return Container(
      color: Colors.grey[900],
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.picture_as_pdf_rounded, size: 48, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Failed to load PDF. Please try again.',
              style: const TextStyle(color: Colors.white60, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _initPdf,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
              label: const Text('Retry', style: TextStyle(color: Colors.white70)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        color: Colors.grey[900],
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Colors.white70),
              SizedBox(height: 16),
              Text(
                'Loading PDF...',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null || _pdfController == null) {
      return _buildErrorWidget();
    }

    return PdfView(
      controller: _pdfController!,
      scrollDirection: Axis.vertical,
      physics: const BouncingScrollPhysics(),
      builders: PdfViewBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) => Container(
          color: Colors.grey[900],
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Colors.white70),
                SizedBox(height: 16),
                Text(
                  'Loading PDF...',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        pageLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(color: Colors.white70),
        ),
        errorBuilder: (_, error) => _buildErrorWidget(),
      ),
    );
  }
}
