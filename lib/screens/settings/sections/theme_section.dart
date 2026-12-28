// lib/screens/settings/sections/theme_section.dart
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../services/settings_service.dart';

class ThemeSection extends StatelessWidget {
  const ThemeSection({super.key});

  @override
  Widget build(BuildContext context) {
    final currentTheme = SettingsService.instance.themeMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 450;
        final options = [
          (
            ThemeMode.dark,
            'settings.theme_dark'.tr(),
            Icons.dark_mode_rounded,
            'settings.theme_dark_desc'.tr(),
          ),
          (
            ThemeMode.light,
            'settings.theme_light'.tr(),
            Icons.light_mode_rounded,
            'settings.theme_light_desc'.tr(),
          ),
          (
            ThemeMode.system,
            'settings.theme_system'.tr(),
            Icons.brightness_auto_rounded,
            'settings.theme_system_desc'.tr(),
          ),
        ];

        if (isNarrow) {
          return Column(
            children: options.map((opt) {
              final isSelected = currentTheme == opt.$1;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildThemeTile(
                  context,
                  mode: opt.$1,
                  title: opt.$2,
                  desc: opt.$4,
                  icon: opt.$3,
                  isSelected: isSelected,
                ),
              );
            }).toList(),
          );
        }

        return Row(
          children: options.map((opt) {
            final isSelected = currentTheme == opt.$1;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _buildThemeTile(
                  context,
                  mode: opt.$1,
                  title: opt.$2,
                  desc: opt.$4,
                  icon: opt.$3,
                  isSelected: isSelected,
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildThemeTile(
    BuildContext context, {
    required ThemeMode mode,
    required String title,
    required String desc,
    required IconData icon,
    required bool isSelected,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () {
        SettingsService.instance.setThemeMode(mode);
      },
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? scheme.primaryContainer.withValues(alpha: 0.3)
              : scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.4),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: isSelected ? scheme.primary : Theme.of(context).hintColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected ? scheme.primary : null,
                  ),
                ),
                const Spacer(),
                if (isSelected)
                  Icon(Icons.check_circle_rounded, color: scheme.primary, size: 18),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              desc,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).hintColor,
                    fontSize: 11,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
