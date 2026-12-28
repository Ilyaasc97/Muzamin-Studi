// lib/screens/settings/sections/storage_cache_section.dart
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../services/audio_cache_service.dart';

class StorageCacheSection extends StatelessWidget {
  final int cacheBytes;
  final int cacheCount;
  final bool isLoadingCache;
  final bool isClearingCache;
  final VoidCallback onClearCache;

  const StorageCacheSection({
    super.key,
    required this.cacheBytes,
    required this.cacheCount,
    required this.isLoadingCache,
    required this.isClearingCache,
    required this.onClearCache,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final String formattedSize = AudioCacheService.formatBytes(cacheBytes);
    final String sizeText = 'settings.cache_size'.tr(namedArgs: {
      'size': formattedSize,
      'count': '$cacheCount',
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'settings.storage_cache_desc'.tr(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).hintColor,
                height: 1.4,
              ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cacheCount > 0
                      ? scheme.primaryContainer.withValues(alpha: 0.6)
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  cacheCount > 0
                      ? Icons.folder_zip_outlined
                      : Icons.folder_off_outlined,
                  color: cacheCount > 0 ? scheme.primary : scheme.outline,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isLoadingCache)
                      const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Text(
                        sizeText,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 13,
                          color: scheme.outline,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'settings.auto_clean_note'.tr(),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.outline,
                                  fontSize: 11,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonalIcon(
                onPressed: (isClearingCache || cacheCount == 0)
                    ? null
                    : onClearCache,
                icon: isClearingCache
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_sweep_outlined, size: 18),
                label: Text('settings.clear_cache_btn'.tr()),
                style: FilledButton.styleFrom(
                  backgroundColor: cacheCount > 0
                      ? scheme.errorContainer.withValues(alpha: 0.7)
                      : null,
                  foregroundColor: cacheCount > 0
                      ? scheme.onErrorContainer
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
