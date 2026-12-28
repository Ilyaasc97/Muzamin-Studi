// lib/screens/settings/sections/latency_section.dart
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../services/settings_service.dart';

class LatencySection extends StatelessWidget {
  const LatencySection({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsService.instance,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final latency = SettingsService.instance.latencyOffsetMs;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'settings.latency_hint'.tr(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).hintColor,
                        ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${latency > 0 ? '+$latency' : latency} ms',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: '-50 ms',
                  onPressed: () {
                    SettingsService.instance.setLatencyOffsetMs(latency - 50);
                  },
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                Expanded(
                  child: Slider(
                    value: latency.toDouble(),
                    min: -1000,
                    max: 1000,
                    divisions: 40,
                    label: '$latency ms',
                    onChanged: (value) {
                      SettingsService.instance.setLatencyOffsetMs(value.round());
                    },
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: '+50 ms',
                  onPressed: () {
                    SettingsService.instance.setLatencyOffsetMs(latency + 50);
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
