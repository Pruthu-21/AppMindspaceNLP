import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace_nlp/models/file_model.dart';
import 'package:mindspace_nlp/pages/file_details_page.dart';
import 'package:mindspace_nlp/pages/preview/file_previewer_page.dart';
import 'package:mindspace_nlp/widgets/custom_audio_player.dart';
import 'package:mindspace_nlp/widgets/custom_video_player.dart';
import 'package:mindspace_nlp/widgets/platform_preview/preview_mobile.dart';

void main() {
  group('FileModel format detection and helpers', () {
    test('detects pdf, mp3, mp4, and photo formats accurately', () {
      expect(FileModel.detectFormat('notes.PDF', null, false), 'pdf');
      expect(FileModel.detectFormat('track.mp3', null, false), 'mp3');
      expect(FileModel.detectFormat('voice.m4a', null, false), 'mp3');
      expect(FileModel.detectFormat('lecture.mp4', null, false), 'mp4');
      expect(FileModel.detectFormat('clip.webm', null, false), 'mp4');
      expect(FileModel.detectFormat('test logo.png', null, false), 'png');
      expect(FileModel.detectFormat('photo.JPEG', null, false), 'png');
      expect(FileModel.detectFormat('banner.webp', null, false), 'png');
      expect(FileModel.detectFormat('folder', null, true), 'folder');
    });

    test('effectiveFormat recovers media/image/pdf type when format is doc or uppercase', () {
      final jpegDoc = FileModel(
        id: '1',
        name: 'photo.jpeg',
        format: 'doc',
        sizeBytes: 1024,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
      );
      expect(jpegDoc.effectiveFormat, 'png');
      expect(FileModel.isImageFormat(jpegDoc.effectiveFormat), isTrue);

      final upperPdf = FileModel(
        id: '2',
        name: 'manual.pdf',
        format: 'PDF',
        sizeBytes: 1024,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
      );
      expect(upperPdf.effectiveFormat, 'pdf');
      expect(FileModel.isPdfFormat(upperPdf.effectiveFormat), isTrue);
      expect(upperPdf.isMedia, isFalse);

      final audio = FileModel(
        id: '3',
        name: 'episode.mp3',
        format: 'audio',
        sizeBytes: 1024,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
      );
      expect(FileModel.isAudioFormat(audio.effectiveFormat), isTrue);
      expect(audio.isMedia, isTrue);

      final video = FileModel(
        id: '4',
        name: 'demo.mp4',
        format: 'MP4',
        sizeBytes: 1024,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
      );
      expect(FileModel.isVideoFormat(video.effectiveFormat), isTrue);
      expect(video.isMedia, isTrue);
    });
  });

  group('FilePreviewerPage rendering by file type', () {
    Widget wrapWithApp(Widget child) {
      return MaterialApp(home: child);
    }

    testWidgets('shows fallback message when previewUrl is empty', (tester) async {
      final file = FileModel(
        id: '10',
        name: 'missing.png',
        format: 'png',
        sizeBytes: 100,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
        previewUrl: '',
      );

      await tester.pumpWidget(wrapWithApp(FilePreviewerPage(file: file)));
      expect(find.text('No preview URL available'), findsOneWidget);
      expect(find.text('missing.png'), findsOneWidget);
    });

    testWidgets('renders NativePdfViewer for pdf files', (tester) async {
      final file = FileModel(
        id: '11',
        name: 'guide.pdf',
        format: 'pdf',
        sizeBytes: 2048,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
        previewUrl: 'https://example.com/guide.pdf',
      );

      await tester.pumpWidget(wrapWithApp(FilePreviewerPage(file: file)));
      expect(find.byType(NativePdfViewer), findsOneWidget);
      expect(find.text('guide.pdf'), findsOneWidget);
    });

    testWidgets('renders CustomVideoPlayer for mp4 files', (tester) async {
      final file = FileModel(
        id: '12',
        name: 'intro.mp4',
        format: 'mp4',
        sizeBytes: 4096,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
        previewUrl: 'https://example.com/intro.mp4',
      );

      await tester.pumpWidget(wrapWithApp(FilePreviewerPage(file: file)));
      expect(find.byType(CustomVideoPlayer), findsOneWidget);
    });

    testWidgets('renders CustomAudioPlayer for mp3 files', (tester) async {
      final file = FileModel(
        id: '13',
        name: 'audio.mp3',
        format: 'mp3',
        sizeBytes: 2048,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
        previewUrl: 'https://example.com/audio.mp3',
      );

      await tester.pumpWidget(wrapWithApp(FilePreviewerPage(file: file)));
      expect(find.byType(CustomAudioPlayer), findsOneWidget);
    });

    testWidgets('renders InteractiveViewer image preview for photo formats', (tester) async {
      final file = FileModel(
        id: '14',
        name: 'photo.jpeg',
        format: 'jpeg',
        sizeBytes: 1024,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
        previewUrl: 'https://example.com/photo.jpeg',
      );

      await tester.pumpWidget(wrapWithApp(FilePreviewerPage(file: file)));
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('FileDetailsPage navigates to FilePreviewerPage when Open / View File tapped', (tester) async {
      final file = FileModel(
        id: '15',
        name: 'test logo.png',
        format: 'png',
        sizeBytes: 1024,
        uploadDate: DateTime(2026),
        ownerName: 'Tester',
        previewUrl: 'https://example.com/logo.png',
      );

      await tester.pumpWidget(wrapWithApp(FileDetailsPage(file: file)));
      expect(find.text('Open / View File'), findsOneWidget);
      await tester.tap(find.text('Open / View File'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FilePreviewerPage), findsOneWidget);
    });
  });
}
