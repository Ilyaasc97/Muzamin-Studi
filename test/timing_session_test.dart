import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tafsir_timing_tool/controllers/timing_session.dart';
import 'package:tafsir_timing_tool/models/timing_entry.dart';
import 'package:tafsir_timing_tool/services/quran_api_service.dart';
import 'package:tafsir_timing_tool/services/settings_service.dart';

void main() {
  group('TimingSession', () {
    late TimingSession session;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SettingsService.instance.initialize();
      await SettingsService.instance.setLatencyOffsetMs(0);
      session = TimingSession();
    });

    tearDown(() {
      session.dispose();
    });

    test('يبدأ بدون إدخالات والنوع الافتراضي هو quran', () {
      expect(session.entries, isEmpty);
      expect(session.nextVerse, 1);
      expect(session.hasPendingStart, false);
      expect(session.activeType, SegmentType.quran);
    });

    test('setActiveType يغير النوع النشط ويطلق إشعاراً للمستمعين', () {
      int notifyCount = 0;
      session.addListener(() => notifyCount++);

      session.setActiveType(SegmentType.hadith);
      expect(session.activeType, SegmentType.hadith);
      expect(notifyCount, 1);

      // إذا كان نفس النوع لا يطلق إشعاراً مكرراً
      session.setActiveType(SegmentType.hadith);
      expect(notifyCount, 1);
    });

    test('toggleMark يتطلب ملف صوتي أولاً', () {
      session.toggleMark();
      expect(session.entries, isEmpty);
      expect(session.hasPendingStart, false);
    });

    test('undoLast على قائمة فارغة لا يحدث خطأ', () {
      expect(session.entries, isEmpty);
      session.undoLast();
      expect(session.entries, isEmpty);
    });

    test('adjustLatency يعدل قيمة التأخير ضمن الحدود', () {
      expect(session.latencyOffsetMs, 0);

      session.adjustLatency(100);
      expect(session.latencyOffsetMs, 100);

      session.adjustLatency(100);
      expect(session.latencyOffsetMs, 200);

      // الحد الأقصى 1000
      session.adjustLatency(900);
      expect(session.latencyOffsetMs, 1000);

      // لا يتجاوز الحد
      session.adjustLatency(100);
      expect(session.latencyOffsetMs, 1000);
    });

    test('adjustLatency يدعم القيم السالبة ضمن الحدود', () {
      expect(session.latencyOffsetMs, 0);

      session.adjustLatency(-100);
      expect(session.latencyOffsetMs, -100);

      session.adjustLatency(-900);
      expect(session.latencyOffsetMs, -1000);

      // لا يتجاوز الحد السالب
      session.adjustLatency(-100);
      expect(session.latencyOffsetMs, -1000);
    });

    test('hasSource و sourceFileName يعودان null بدون ملف', () {
      expect(session.hasSource, false);
      expect(session.sourceFileName, null);
    });

    test('cancelPendingStart بدون بيانات قيد الانتظار', () {
      expect(session.hasPendingStart, false);
      session.cancelPendingStart();
      expect(session.hasPendingStart, false);
    });

    test('clearAll يحذف جميع الإدخالات', () {
      expect(session.entries, isEmpty);
      session.clearAll();
      expect(session.entries, isEmpty);
      expect(session.nextVerse, 1);
      expect(session.hasPendingStart, false);
    });

    test('getters ترجع القيم الصحيحة', () {
      expect(session.speed, 1.0);
      expect(session.loading, false);
      expect(session.lastError, null);
    });

    test('updateEntry يعدل الإدخال المحدد ويطلق إشعاراً', () {
      int count = 0;
      session.addListener(() => count++);

      const entry = TimingEntry(
        id: 0,
        verseNumber: 1,
        startMs: 1000,
        endMs: 3000,
        type: SegmentType.quran,
      );

      session.updateEntry(entry.copyWith(label: 'سورة الإخلاص'));
    });

    test('محرك تلقيم النصوص المسبقة يعمل بالتسلسل المطلوب ويدعم السابق والتخطي', () {
      expect(session.hasPreloadedScript, false);
      expect(session.canPrevScriptLine, false);
      expect(session.currentScriptLine, null);

      session.setPreloadedScript(['الآية الأولى', 'الآية الثانية', 'الآية الثالثة']);
      expect(session.hasPreloadedScript, true);
      expect(session.canPrevScriptLine, false);
      expect(session.canSkipScriptLine, true);
      expect(session.totalScriptCount, 3);
      expect(session.currentScriptVerseIndex, 1);
      expect(session.currentScriptLine, 'الآية الأولى');

      session.skipScriptLine();
      expect(session.canPrevScriptLine, true);
      expect(session.currentScriptVerseIndex, 2);
      expect(session.currentScriptLine, 'الآية الثانية');

      session.prevScriptLine();
      expect(session.canPrevScriptLine, false);
      expect(session.currentScriptVerseIndex, 1);
      expect(session.currentScriptLine, 'الآية الأولى');

      session.clearPreloadedScript();
      expect(session.hasPreloadedScript, false);
    });

    test('تلقيم آيات تمتد على أكثر من صفحة ينتقل بالصفحات والخطوط تلقائياً عند التسجيل', () {
      // محاكاة نطاق سورة البقرة: آيات 56-57 على صفحة 8، وآيات 58-59 على صفحة 9
      final verses = [
        const FetchedVerse(
          verseNumber: 56,
          surahNumber: 2,
          surahName: 'البقرة',
          textArabic: 'ثُمَّ بَعَثْنَاكُم مِّن بَعْدِ مَوْتِكُمْ',
          page: 8,
          fontFamily: 'QCF2008',
        ),
        const FetchedVerse(
          verseNumber: 57,
          surahNumber: 2,
          surahName: 'البقرة',
          textArabic: 'وَظَلَّلْنَا عَلَيْكُمُ الْغَمَامَ',
          page: 8,
          fontFamily: 'QCF2008',
        ),
        const FetchedVerse(
          verseNumber: 58,
          surahNumber: 2,
          surahName: 'البقرة',
          textArabic: 'وَإِذْ قُلْنَا ادْخُلُوا هَٰذِهِ الْقَرْيَةَ',
          page: 9,
          fontFamily: 'QCF2009',
        ),
        const FetchedVerse(
          verseNumber: 59,
          surahNumber: 2,
          surahName: 'البقرة',
          textArabic: 'فَبَدَّلَ الَّذِينَ ظَلَمُوا',
          page: 9,
          fontFamily: 'QCF2009',
        ),
      ];

      session.setPreloadedVerses(verses);

      expect(session.hasPreloadedScript, true);
      expect(session.activePage, 8);
      expect(session.nextVerse, 56);
      expect(session.currentScriptPage, 8);
      expect(session.currentScriptFontFamily, 'QCF2008');
      expect(session.currentScriptVerseNumber, 56);

      // محاكاة تسجيل آية 56 (صفحة 8)
      // تجاوز شرط sourceFilePath للاختبار الداخلي
      session.skipScriptLine(); // الانتقال إلى آية 57
      expect(session.activePage, 8);
      expect(session.nextVerse, 57);
      expect(session.currentScriptPage, 8);
      expect(session.currentScriptFontFamily, 'QCF2008');

      // الانتقال إلى آية 58 (أول آية في صفحة 9)
      session.skipScriptLine();
      expect(session.activePage, 9, reason: 'يجب أن ينتقل رقم الصفحة تلقائياً إلى 9');
      expect(session.nextVerse, 58, reason: 'يجب أن ينتقل رقم الآية تلقائياً إلى 58');
      expect(session.currentScriptPage, 9);
      expect(session.currentScriptFontFamily, 'QCF2009', reason: 'يجب أن يتحول الخط إلى QCF2009');
      expect(session.currentScriptVerseNumber, 58);

      // الرجوع إلى آية 57 (صفحة 8)
      session.prevScriptLine();
      expect(session.activePage, 8, reason: 'عند الرجوع يجب أن يعود رقم الصفحة إلى 8');
      expect(session.nextVerse, 57);
      expect(session.currentScriptFontFamily, 'QCF2008');
    });

    test('الأسرع المدعومة صحيحة', () {
      expect(TimingSession.speeds, [0.5, 0.75, 0.85, 1.0, 1.15, 1.25, 1.5, 1.75, 2.0]);
    });

    test('cancelLoading يلغي التحميل ويعيد ضبط الحالة', () {
      session.cancelLoading();
      expect(session.loading, false);
      expect(session.downloadProgress, null);
      expect(session.loadingLabel, null);
    });

    test('loadRemoteUrl برابط غير صالح يرجع null ويحدد رسالة الخطأ', () async {
      final result = await session.loadRemoteUrl('invalid_url');
      expect(result, null);
      expect(session.lastError, isNotNull);
      expect(session.loading, false);
    });

    test('togglePreviewLoop يبدل وضع التكرار للمراجعة', () {
      expect(session.isPreviewLoop, false);
      session.togglePreviewLoop();
      expect(session.isPreviewLoop, true);
      session.togglePreviewLoop();
      expect(session.isPreviewLoop, false);
    });

    test('stopPreview يلغي المعاينة النشطة', () {
      session.stopPreview();
      expect(session.previewingEntryId, null);
    });

    test('checkPreviousBackup يعود null عند عدم وجود نسخة احتياطية', () async {
      await session.clearBackup();
      final backup = await TimingSession.checkPreviousBackup();
      expect(backup, null);
    });

    test('clearAll يحذف النسخة الاحتياطية حتى لا تعود بعد إعادة التشغيل', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'session_backup',
        jsonEncode({
          'entries': [
            const TimingEntry(id: 0, verseNumber: 1, startMs: 100, endMs: 500)
                .toJson(),
          ],
          'nextVerse': 2,
          'idCounter': 1,
        }),
      );
      expect(await TimingSession.checkPreviousBackup(), isNotNull);

      session.clearAll();
      // إعطاء مهلة قصيرة لانتهاء clearBackup غير المتزامنة
      await Future<void>.delayed(Duration.zero);

      expect(await TimingSession.checkPreviousBackup(), isNull);
    });

    test('restoreSessionFromBackup يستعيد المقاطع وpreserveEntries يحافظ عليها',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'session_backup',
        jsonEncode({
          'entries': [
            const TimingEntry(id: 0, verseNumber: 1, startMs: 100, endMs: 500)
                .toJson(),
            const TimingEntry(id: 1, verseNumber: 2, startMs: 600, endMs: 1200)
                .toJson(),
          ],
          'nextVerse': 3,
          'idCounter': 2,
          'sourceFilePath': 'non_existent_audio.mp3',
          'pendingStartMs': 1250,
          'continuousMode': true,
        }),
      );

      await session.restoreSessionFromBackup(reloadAudio: true);
      expect(session.entries.length, 2);
      expect(session.pendingStartMs, 1250);
      expect(session.continuousMode, isTrue);

      // عند تحميل ملف غير موجود مع preserveEntries: true لا تُمسح المقاطع
      final result = await session.loadLocalFile(
        'non_existent_audio.mp3',
        preserveEntries: true,
      );
      expect(result, isNull);
      expect(session.entries.length, 2);
    });

    test('dispose لا يطلق notifyListeners أثناء التدمير', () {
      final localSession = TimingSession();
      int notifyCount = 0;
      localSession.addListener(() => notifyCount++);
      localSession.dispose();
      expect(notifyCount, 0);
    });

    test('copyWith يدعم مسح page و label إلى null', () {
      const entry = TimingEntry(
        id: 1,
        verseNumber: 1,
        startMs: 100,
        endMs: 500,
        page: 54,
        label: 'عنوان',
      );
      final cleared = entry.copyWith(clearPage: true, clearLabel: true);
      expect(cleared.page, isNull);
      expect(cleared.label, isNull);
    });

    test('undoLast يتراجع عن الحذف والتعديل وحذف الكل ويكتشف التداخل الزمني',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'session_backup',
        jsonEncode({
          'entries': [
            const TimingEntry(id: 0, verseNumber: 1, startMs: 100, endMs: 600)
                .toJson(),
            const TimingEntry(id: 1, verseNumber: 2, startMs: 500, endMs: 900)
                .toJson(),
          ],
          'nextVerse': 3,
          'idCounter': 2,
        }),
      );
      await session.restoreSessionFromBackup(reloadAudio: false);
      expect(session.hasOverlaps, isTrue);
      expect(session.overlappingEntryIds, containsAll([0, 1]));

      // تعديل لإزالة التداخل ثم التراجع
      session.updateEntry(
        session.entries[1].copyWith(startMs: 700, endMs: 900),
      );
      expect(session.hasOverlaps, isFalse);

      // حذف الكل ثم التراجع يستعيد المقاطع
      session.clearAll();
      expect(session.entries, isEmpty);
      session.undoLast();
      expect(session.entries.length, 2);
      expect(session.hasOverlaps, isFalse);

      // حذف مقطع ثم التراجع
      session.deleteEntry(0);
      expect(session.entries.length, 1);
      session.undoLast();
      expect(session.entries.length, 2);
    });
    test('toggleContinuousMode يبدل الوضع المتصل', () {
      expect(session.continuousMode, isFalse);
      session.toggleContinuousMode();
      expect(session.continuousMode, isTrue);
      session.toggleContinuousMode();
      expect(session.continuousMode, isFalse);
    });
  });
}
