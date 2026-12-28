import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../../../services/settings_service.dart';
import '../../../widgets/common/desktop_window_controls.dart';
import '../../../widgets/common/language_selector.dart';
import '../../../widgets/dialogs/user_guide_dialog.dart';
import '../../settings/settings_screen.dart';

class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(65);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;

    return AppBar(
      toolbarHeight: 64,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: scheme.surface,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: scheme.outlineVariant.withValues(alpha: isLight ? 0.7 : 0.4),
        ),
      ),
      title: DragToMoveArea(
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.3),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/icons/app_icon.png',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.graphic_eq_rounded,
                        size: 22,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'app_title'.tr(),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16.5,
                          color: scheme.onSurface,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary
                              .withValues(alpha: isLight ? 0.12 : 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          'STUDIO',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'app_subtitle'.tr(),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      centerTitle: false,
      actions: [
        // زر الدليل الترحيبي والتعليمات
        IconButton.filledTonal(
          tooltip: 'guide.dialog_title'.tr(),
          style: IconButton.styleFrom(
            backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => UserGuideDialog.show(context),
          icon: Icon(Icons.help_outline_rounded, size: 19, color: scheme.primary),
        ),
        const SizedBox(width: 6),

        // زر التبديل السريع بين الوضعين النهاري والليلي
        IconButton.filledTonal(
          tooltip: 'تبديل الوضع (Dark / Light)',
          style: IconButton.styleFrom(
            backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () {
            final newMode = Theme.of(context).brightness == Brightness.dark
                ? ThemeMode.light
                : ThemeMode.dark;
            SettingsService.instance.setThemeMode(newMode);
          },
          icon: Icon(
            Theme.of(context).brightness == Brightness.dark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded,
            size: 19,
            color: scheme.primary,
          ),
        ),
        const SizedBox(width: 6),

        // زر الإعدادات
        IconButton.filledTonal(
          tooltip: 'common.settings'.tr(),
          style: IconButton.styleFrom(
            backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ),
          icon: Icon(
            Icons.settings_outlined,
            size: 19,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),

        // محدد اللغة
        const LanguageSelector(),

        if (DesktopWindowControls.isSupported) ...[
          const SizedBox(width: 10),
          Container(
            height: 24,
            width: 1,
            color: scheme.outlineVariant.withValues(alpha: isLight ? 0.6 : 0.35),
          ),
          const SizedBox(width: 6),
          const DesktopWindowControls(height: 38),
          const SizedBox(width: 6),
        ] else
          const SizedBox(width: 12),
      ],
    );
  }
}
