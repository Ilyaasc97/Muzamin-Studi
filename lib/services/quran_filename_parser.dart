import 'quran_api_service.dart';

class ParsedQuranFileInfo {
  const ParsedQuranFileInfo({
    required this.surah,
    this.fromVerse,
    this.toVerse,
  });

  final SurahInfo surah;
  final int? fromVerse;
  final int? toVerse;
}

/// محلّل ذكي لأسماء ملفات التفسير والقرآن (بما فيها التسميات الصومالية مثل `028-CIMRAN30-46.mp3`)
class QuranFilenameParser {
  QuranFilenameParser._();

  static ParsedQuranFileInfo? parse(String? fileName) {
    if (fileName == null || fileName.trim().isEmpty) return null;

    // إزالة الامتداد
    final baseName = fileName.replaceFirst(RegExp(r'\.[^.]+$'), '');

    // 1. البحث عن اسم سورة عربي أو لاتيني/صومالي داخل الاسم
    final surahMatch = _findSurahInText(baseName);
    if (surahMatch != null) {
      final afterSurah = baseName.substring(surahMatch.endIndex);
      final range = _extractVerseRange(afterSurah) ?? _extractVerseRange(baseName);
      final fromV = range?.$1.clamp(1, surahMatch.surah.totalVerses);
      final toV = range?.$2.clamp(fromV ?? 1, surahMatch.surah.totalVerses);
      return ParsedQuranFileInfo(
        surah: surahMatch.surah,
        fromVerse: fromV,
        toVerse: toV,
      );
    }

    // 2. إن لم يوجد اسم سورة، نحاول استخراج رقم سورة قياسي في البداية متبوعاً بنطاق آيات
    final numMatch = RegExp(r'^(\d{1,3})[-_\s]+(\d{1,3})\s*[-–_]+\s*(\d{1,3})')
        .firstMatch(baseName.trim());
    if (numMatch != null) {
      final surahNum = int.tryParse(numMatch.group(1)!);
      if (surahNum != null && surahNum >= 1 && surahNum <= 114) {
        final surah = QuranApiService.getSurahByNumber(surahNum);
        if (surah != null) {
          final a = int.parse(numMatch.group(2)!).clamp(1, surah.totalVerses);
          final b = int.parse(numMatch.group(3)!).clamp(a, surah.totalVerses);
          return ParsedQuranFileInfo(surah: surah, fromVerse: a, toVerse: b);
        }
      }
    }

    return null;
  }

  static (int, int)? _extractVerseRange(String text) {
    final match = RegExp(r'(\d{1,3})\s*[-–_]+\s*(\d{1,3})').firstMatch(text);
    if (match == null) return null;
    final from = int.tryParse(match.group(1)!);
    final to = int.tryParse(match.group(2)!);
    if (from == null || to == null || from < 1 || to < from) return null;
    return (from, to);
  }

  static _SurahTextMatch? _findSurahInText(String baseName) {
    // أ) مطابقة الاسم العربي
    final normArabicInput = _normalizeArabic(baseName);
    for (final surah in QuranApiService.surahs) {
      final normSurah = _normalizeArabic(surah.nameArabic);
      final idx = normArabicInput.indexOf(normSurah);
      if (idx != -1) {
        return _SurahTextMatch(surah, baseName.length);
      }
    }

    // ب) مطابقة الأسماء اللاتينية والصومالية (عبر استخراج مقاطع الحروف المتصلة)
    final tokenMatches = RegExp(r'[A-Za-z]+').allMatches(baseName).toList();
    for (int i = 0; i < tokenMatches.length; i++) {
      final m = tokenMatches[i];
      final rawToken = m.group(0)!;
      final normToken = _normalizeLatin(rawToken);
      if (normToken.length < 3) continue;

      // تجاهل الألفاظ العامة الشائعة في أسماء الدروس
      if (_ignoredTokens.contains(normToken)) continue;

      // جرّب دمج كلمتين متتاليتين (مثل Aal Imran أو Al Baqara)
      String? combinedNorm;
      int combinedEnd = m.end;
      if (i + 1 < tokenMatches.length) {
        combinedNorm = _normalizeLatin('$rawToken${tokenMatches[i + 1].group(0)!}');
        combinedEnd = tokenMatches[i + 1].end;
      }

      for (final surah in QuranApiService.surahs) {
        final normSurah = _normalizeLatin(surah.nameEnglish);
        if (normToken == normSurah) {
          return _SurahTextMatch(surah, m.end);
        }
        if (combinedNorm != null && combinedNorm == normSurah) {
          return _SurahTextMatch(surah, combinedEnd);
        }
      }
    }

    // مطابقة جزئية مرنة إذا لم نجد تطابقاً تاماً (تجنّب تطابق كلمات قصيرة داخل كلمات غير ذات صلة مثل tur في lecture)
    for (final m in tokenMatches) {
      final normToken = _normalizeLatin(m.group(0)!);
      if (normToken.length < 5 || _ignoredTokens.contains(normToken)) continue;
      for (final surah in QuranApiService.surahs) {
        final normSurah = _normalizeLatin(surah.nameEnglish);
        if (normSurah.startsWith(normToken)) {
          return _SurahTextMatch(surah, m.end);
        }
      }
    }

    return null;
  }

  static const Set<String> _ignoredTokens = {
    'tafsir',
    'tafseer',
    'surah',
    'sura',
    'suurah',
    'suurad',
    'ayat',
    'ayah',
    'lesson',
    'dars',
    'cashar',
    'sheikh',
    'sheekh',
    'somali',
    'audio',
    'part',
    'qeyb',
  };

  static String _normalizeArabic(String input) {
    return input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'[إأآا]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[-_]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// توحيد التهجئة اللاتينية والصومالية (مثلاً: CIMRAN -> imran، RAXMAAN -> rahman)
  static String _normalizeLatin(String input) {
    var s = input.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    // إزالة أداة التعريف العربية في البداية
    s = s.replaceFirst(RegExp(r'^(aal|al|an|ar|as|at|ash|az|ad)'), '');
    // تحويلات الإملاء الصومالي إلى المقابل الإنجليزي الموحّد
    s = s
        .replaceAll('x', 'h')
        .replaceAll('c', '')
        .replaceAll('dh', 'd')
        .replaceAll('ow', 'aw')
        .replaceAll('aa', 'a')
        .replaceAll('ee', 'e')
        .replaceAll('ii', 'i')
        .replaceAll('oo', 'o')
        .replaceAll('uu', 'u');
    // إزالة h الزائدة في نهاية الكلمات (Baqarah == Baqara)
    if (s.length > 3 && s.endsWith('h')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }
}

class _SurahTextMatch {
  const _SurahTextMatch(this.surah, this.endIndex);
  final SurahInfo surah;
  final int endIndex;
}
