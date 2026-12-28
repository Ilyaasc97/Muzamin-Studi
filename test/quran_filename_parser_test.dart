import 'package:flutter_test/flutter_test.dart';
import 'package:tafsir_timing_tool/services/quran_filename_parser.dart';

void main() {
  group('QuranFilenameParser', () {
    test('يستخرج السورة ونطاق الآيات من تسمية صومالية مثل 028-CIMRAN30-46.mp3',
        () {
      final parsed = QuranFilenameParser.parse('028-CIMRAN30-46.mp3');
      expect(parsed, isNotNull);
      expect(parsed!.surah.number, 3);
      expect(parsed.fromVerse, 30);
      expect(parsed.toVerse, 46);
    });

    test('يستخرج السورة ونطاق الآيات من تسمية إنجليزية مثل 002-Al-Baqarah_1-20.mp3',
        () {
      final parsed = QuranFilenameParser.parse('002-Al-Baqarah_1-20.mp3');
      expect(parsed, isNotNull);
      expect(parsed!.surah.number, 2);
      expect(parsed.fromVerse, 1);
      expect(parsed.toVerse, 20);
    });

    test('يستخرج السورة من تسمية عربية مثل 015_آل_عمران_30-46.mp3', () {
      final parsed = QuranFilenameParser.parse('015_آل_عمران_30-46.mp3');
      expect(parsed, isNotNull);
      expect(parsed!.surah.number, 3);
      expect(parsed.fromVerse, 30);
      expect(parsed.toVerse, 46);
    });

    test('يتعرف على أسماء صومالية أخرى مثل RAXMAAN و YASIN', () {
      final rahman = QuranFilenameParser.parse('055-RAXMAAN-1-15.mp3');
      expect(rahman?.surah.number, 55);
      expect(rahman?.fromVerse, 1);
      expect(rahman?.toVerse, 15);

      final yasin = QuranFilenameParser.parse('YASIN_1-30.mp3');
      expect(yasin?.surah.number, 36);
      expect(yasin?.fromVerse, 1);
      expect(yasin?.toVerse, 30);
    });

    test('يرجع null عند عدم وجود سورة أو نطاق مفهوم', () {
      expect(QuranFilenameParser.parse('random_lecture.mp3'), isNull);
      expect(QuranFilenameParser.parse(null), isNull);
    });
  });
}
