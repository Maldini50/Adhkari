import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:adhkari/main.dart' as adhkari;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('default Quran recitation reaches playing state on Android',
      (tester) async {
    await adhkari.main();

    // Startup opens local storage and initializes the audio service. Avoid
    // pumpAndSettle here because the home screen has a live clock.
    var ready = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('القرآن').evaluate().isNotEmpty) {
        ready = true;
        break;
      }
    }
    expect(ready, isTrue, reason: 'The app did not finish startup.');

    await tester.tap(find.text('القرآن').last);
    await tester.pump();
    var libraryVisible = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('مكتبة التلاوات').evaluate().isNotEmpty) {
        libraryVisible = true;
        break;
      }
    }
    expect(libraryVisible, isTrue, reason: 'The Quran screen did not load.');

    await tester.tap(find.text('مكتبة التلاوات'));
    await tester.pump();
    var playButtonVisible = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('تشغيل السورة المختارة').evaluate().isNotEmpty) {
        playButtonVisible = true;
        break;
      }
    }
    expect(playButtonVisible, isTrue,
        reason: 'The saved reciter or its Hafs recitation did not load.');

    final playButton = find.text('تشغيل السورة المختارة');
    await tester.ensureVisible(playButton);
    await tester.pump();
    await tester.tap(playButton);
    await tester.pump();
    await tester.ensureVisible(find.text('التحكم في التلاوة'));
    await tester.pump();

    // This checks the actual just_audio PlayerState, not merely that the
    // catalogue returned a URL or that an HTTP request succeeded.
    var playing = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.byIcon(Icons.pause_circle_filled).evaluate().isNotEmpty) {
        playing = true;
        break;
      }
    }
    expect(playing, isTrue,
        reason: 'just_audio never reported that Quran playback started.');

    // A ready icon alone is not enough: require a known duration and a
    // position greater than zero to prove that decoded playback is advancing.
    var durationLoaded = false;
    var positionAdvanced = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      final sliders = tester.widgetList<Slider>(find.byType(Slider));
      if (sliders.isNotEmpty && sliders.first.max > 1) {
        durationLoaded = true;
        if (sliders.first.value > 0) {
          positionAdvanced = true;
          break;
        }
      }
    }
    expect(durationLoaded, isTrue,
        reason: 'The audio player did not report a track duration.');
    expect(positionAdvanced, isTrue,
        reason: 'The audio position did not advance after playback started.');
  });
}
