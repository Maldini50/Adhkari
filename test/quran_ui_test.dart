import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran.dart';
import 'package:adhkari/quran_screen.dart';
import 'package:adhkari/store.dart';

class MemoryQuranStore extends LocalStore {
  @override
  Future<String?> readSection(String name) async => null;
  @override
  Future<void> writeSection(String name, String json) async {}
}

void main() {
  testWidgets('reader opens verses and displays attributed tafsir',
      (tester) async {
    final c = parseCorpus(File('assets/quran/corpus.json').readAsStringSync());
    final s = QuranState(MemoryQuranStore());
    await tester.pumpWidget(MaterialApp(
        home: QuranReader(
            corpus: c,
            state: s,
            ar: false,
            initialPage: 1,
            initialId: 2,
            verses: true)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tafsir'), findsWidgets);
    await tester.ensureVisible(find.byIcon(Icons.info_outline).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.info_outline).first);
    await tester.pumpAndSettle();
    expect(find.text('Tafsir Muyassar · King Fahd Complex'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    s.dispose();
  });
}
