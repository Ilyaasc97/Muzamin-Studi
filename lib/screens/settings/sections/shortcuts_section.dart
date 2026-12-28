// lib/screens/settings/sections/shortcuts_section.dart
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../services/settings_service.dart';
import '../widgets/shortcut_picker_dialog.dart';

class ShortcutsSection extends StatelessWidget {
  const ShortcutsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsService.instance;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return Column(
          children: SettingsService.shortcutKeys.map((action) {
            final currentKey = settings.shortcuts[action] ??
                settings.defaultShortcuts[action] ??
                '';
            final actionKey = SettingsService.getActionKey(action);
            final fallback = SettingsService.shortcutLabels[action] ?? action;
            final label = actionKey.tr() != actionKey ? actionKey.tr() : fallback;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: InkWell(
                onTap: () => _showShortcutPickerDialog(context, action),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          settings.formatKeyForDisplay(currentKey),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: Theme.of(context).hintColor,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Future<void> _showShortcutPickerDialog(
    BuildContext context,
    String action,
  ) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => ShortcutPickerDialog(
        action: action,
        currentKey: SettingsService.instance.shortcuts[action] ??
            SettingsService.instance.defaultShortcuts[action] ??
            '',
      ),
    );

    if (result != null &&
        result != SettingsService.instance.shortcuts[action]) {
      await SettingsService.instance.setShortcut(action, result);
    }
  }
}
