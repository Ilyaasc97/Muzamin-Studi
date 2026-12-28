// lib/screens/settings/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:window_manager/window_manager.dart';
import '../../services/audio_cache_service.dart';
import '../../services/settings_service.dart';
import '../../widgets/common/desktop_window_controls.dart';
import 'sections/folders_section.dart';
import 'sections/latency_section.dart';
import 'sections/shortcuts_section.dart';
import 'sections/storage_cache_section.dart';
import 'sections/theme_section.dart';
import 'widgets/settings_section_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _cacheBytes = 0;
  int _cacheCount = 0;
  bool _isLoadingCache = true;
  bool _isClearingCache = false;

  @override
  void initState() {
    super.initState();
    _refreshCacheStats();
  }

  Future<void> _refreshCacheStats() async {
    final bytes = await AudioCacheService.instance.getCacheSizeBytes();
    final count = await AudioCacheService.instance.getCacheFileCount();
    if (mounted) {
      setState(() {
        _cacheBytes = bytes;
        _cacheCount = count;
        _isLoadingCache = false;
      });
    }
  }

  Future<void> _clearCache() async {
    setState(() => _isClearingCache = true);
    final result = await AudioCacheService.instance.clearCache();
    await _refreshCacheStats();
    if (mounted) {
      setState(() => _isClearingCache = false);
      final formattedSize = AudioCacheService.formatBytes(result.bytesFreed);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.filesDeleted > 0
                ? 'settings.clear_cache_success'.tr(namedArgs: {'size': formattedSize})
                : 'settings.cache_empty'.tr(),
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _resetShortcutsToDefaults() async {
    await SettingsService.instance.resetShortcutsToDefault();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('settings.reset_shortcuts_success'.tr())),
      );
    }
  }

  void _resetAllToDefaults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('settings.reset_all_title'.tr()),
        content: Text('settings.reset_all_warning'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text('settings.restore_all'.tr()),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await SettingsService.instance.resetShortcutsToDefault();
      await SettingsService.instance.setThemeMode(ThemeMode.dark);
      await SettingsService.instance.setLatencyOffsetMs(0);
      await SettingsService.instance.setDefaultAudioDir(null);
      await SettingsService.instance.setDefaultExportDir(null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('settings.reset_all_success'.tr())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: DragToMoveArea(
          child: SizedBox(
            height: 56,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('settings.title'.tr()),
            ),
          ),
        ),
        centerTitle: false,
        actions: [
          TextButton.icon(
            onPressed: _resetAllToDefaults,
            icon: const Icon(Icons.restore_rounded, size: 18),
            label: Text('settings.reset_all'.tr()),
          ),
          if (DesktopWindowControls.isSupported) ...[
            const SizedBox(width: 8),
            Container(
              height: 20,
              width: 1,
              color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(width: 6),
            const DesktopWindowControls(height: 38),
            const SizedBox(width: 6),
          ] else
            const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              // قسم المظهر والثيم
              SettingsSectionCard(
                title: 'settings.appearance'.tr(),
                icon: Icons.palette_outlined,
                child: const ThemeSection(),
              ),
              const SizedBox(height: 16),

              // قسم تعويض زمن الاستجابة
              SettingsSectionCard(
                title: 'settings.latency_offset'.tr(),
                icon: Icons.timer_outlined,
                child: const LatencySection(),
              ),
              const SizedBox(height: 16),

              // قسم مجلدات العمل الافتراضية
              SettingsSectionCard(
                title: 'settings.folders_title'.tr(),
                icon: Icons.folder_open_rounded,
                child: const FoldersSection(),
              ),
              const SizedBox(height: 16),

              // قسم اختصارات لوحة المفاتيح
              SettingsSectionCard(
                title: 'settings.shortcuts_title'.tr(),
                icon: Icons.keyboard_outlined,
                trailing: TextButton.icon(
                  onPressed: _resetShortcutsToDefaults,
                  icon: const Icon(Icons.restore_rounded, size: 16),
                  label: Text('settings.reset_shortcuts'.tr()),
                ),
                child: const ShortcutsSection(),
              ),
              const SizedBox(height: 16),

              // قسم ذاكرة التخزين المؤقت للملفات الصوتية
              SettingsSectionCard(
                title: 'settings.storage_cache_title'.tr(),
                icon: Icons.storage_rounded,
                child: StorageCacheSection(
                  cacheBytes: _cacheBytes,
                  cacheCount: _cacheCount,
                  isLoadingCache: _isLoadingCache,
                  isClearingCache: _isClearingCache,
                  onClearCache: _clearCache,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
