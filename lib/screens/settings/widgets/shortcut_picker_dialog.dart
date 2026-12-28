// lib/screens/settings/widgets/shortcut_picker_dialog.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../services/settings_service.dart';

class ShortcutPickerDialog extends StatefulWidget {
  final String action;
  final String currentKey;

  const ShortcutPickerDialog({
    super.key,
    required this.action,
    required this.currentKey,
  });

  @override
  State<ShortcutPickerDialog> createState() => _ShortcutPickerDialogState();
}

class _ShortcutPickerDialogState extends State<ShortcutPickerDialog> {
  late String _capturedKey;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _capturedKey = widget.currentKey;
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !HardwareKeyboard.instance.isAltPressed &&
        !HardwareKeyboard.instance.isMetaPressed) {
      Navigator.pop(context);
      return;
    }

    if (key == LogicalKeyboardKey.backspace &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !HardwareKeyboard.instance.isAltPressed &&
        !HardwareKeyboard.instance.isMetaPressed) {
      setState(() => _capturedKey = '');
      return;
    }

    if (key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight) {
      return;
    }

    final List<String> parts = [];
    if (HardwareKeyboard.instance.isControlPressed) parts.add('Control');
    if (HardwareKeyboard.instance.isAltPressed) parts.add('Alt');
    if (HardwareKeyboard.instance.isShiftPressed) parts.add('Shift');
    if (HardwareKeyboard.instance.isMetaPressed) parts.add('Meta');

    String keyName = SettingsService.getLogicalKeyName(key);
    parts.add(keyName);

    setState(() {
      _capturedKey = parts.join('+');
    });
  }

  @override
  Widget build(BuildContext context) {
    final actionKey = SettingsService.getActionKey(widget.action);
    final fallback =
        SettingsService.shortcutLabels[widget.action] ?? widget.action;
    final actionName = actionKey.tr() != actionKey ? actionKey.tr() : fallback;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (node, event) {
        _handleKeyEvent(event);
        return KeyEventResult.handled;
      },
      child: AlertDialog(
        title: Text('${'settings.change_shortcut'.tr()}: $actionName'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'settings.press_keys_prompt'.tr(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.keyboard_rounded,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    SettingsService.instance.formatKeyForDisplay(_capturedKey),
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'settings.shortcut_dialog_hint'.tr(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).hintColor,
                  ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: _capturedKey.isEmpty
                ? null
                : () => Navigator.pop(context, _capturedKey),
            child: Text('settings.save'.tr()),
          ),
        ],
      ),
    );
  }
}
