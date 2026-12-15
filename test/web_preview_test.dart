@TestOn('browser')
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace_nlp/models/file_model.dart';
import 'package:mindspace_nlp/pages/preview/file_previewer_page.dart';
import 'package:mindspace_nlp/widgets/custom_audio_player.dart';
import 'package:mindspace_nlp/widgets/custom_video_player.dart';

void main() {
  const tinyPngDataUri =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

  testWidgets('Web FilePreviewerPage mounts HtmlElementView for photos instead of stub text', (tester) async {
    final file = FileModel(
      id: '101',
      name: 'test logo.png',
      format: 'png',
      sizeBytes: 128,
      uploadDate: DateTime(2026),
      ownerName: 'Tester',
      previewUrl: tinyPngDataUri,
    );

    await tester.pumpWidget(MaterialApp(home: FilePreviewerPage(file: file)));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Web Image: $tinyPngDataUri'), findsNothing);
    final viewFinder = find.byType(HtmlElementView);
    expect(viewFinder, findsOneWidget);
    final view = tester.widget<HtmlElementView>(viewFinder);
    expect(view.viewType, startsWith('msnlp-web-img-'));
  });

  testWidgets('Web FilePreviewerPage mounts HtmlElementView for PDFs instead of stub text', (tester) async {
    final file = FileModel(
      id: '102',
      name: 'manual.pdf',
      format: 'pdf',
      sizeBytes: 512,
      uploadDate: DateTime(2026),
      ownerName: 'Tester',
      previewUrl: 'data:application/pdf;base64,JVBERi0xLjAK',
    );

    await tester.pumpWidget(MaterialApp(home: FilePreviewerPage(file: file)));
    await tester.pump();

    expect(find.textContaining('Web PDF Player:'), findsNothing);
    final viewFinder = find.byType(HtmlElementView);
    expect(viewFinder, findsOneWidget);
    final view = tester.widget<HtmlElementView>(viewFinder);
    expect(view.viewType, startsWith('msnlp-web-pdf-'));
  });

  testWidgets('Web FilePreviewerPage mounts HtmlElementView and keeps Back button visible for MP4', (tester) async {
    final file = FileModel(
      id: '103',
      name: 'lesson.mp4',
      format: 'mp4',
      sizeBytes: 1024,
      uploadDate: DateTime(2026),
      ownerName: 'Tester',
      previewUrl: 'https://example.invalid/lesson.mp4',
    );

    await tester.pumpWidget(MaterialApp(home: FilePreviewerPage(file: file, autoPlay: true)));
    await tester.pump();

    expect(find.byType(CustomVideoPlayer), findsOneWidget);
    expect(find.text('lesson.mp4'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    final viewFinder = find.byType(HtmlElementView);
    expect(viewFinder, findsOneWidget);
    final view = tester.widget<HtmlElementView>(viewFinder);
    expect(view.viewType, startsWith('msnlp-web-video-'));
  });

  testWidgets('Web FilePreviewerPage mounts HtmlElementView for MP3 without autoplay crash', (tester) async {
    final file = FileModel(
      id: '104',
      name: 'track.mp3',
      format: 'mp3',
      sizeBytes: 1024,
      uploadDate: DateTime(2026),
      ownerName: 'Tester',
      previewUrl: 'https://example.invalid/track.mp3',
    );

    await tester.pumpWidget(MaterialApp(home: FilePreviewerPage(file: file, autoPlay: true)));
    await tester.pump();

    expect(find.byType(CustomAudioPlayer), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    final viewFinder = find.byType(HtmlElementView);
    expect(viewFinder, findsOneWidget);
    final view = tester.widget<HtmlElementView>(viewFinder);
    expect(view.viewType, startsWith('msnlp-web-audio-'));
  });
}
