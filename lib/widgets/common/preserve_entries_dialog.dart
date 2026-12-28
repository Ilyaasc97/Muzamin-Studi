import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../controllers/timing_session.dart';

/// يسأل المستخدم عند فتح ملف صوتي جديد مع وجود مقاطع حالية:
/// يعيد `true` للاحتفاظ بالمقاطع، و`false` للبدء من جديد، و`null` للإلغاء.
Future<bool?> confirmPreserveEntriesIfNeeded(
  BuildContext context,
  TimingSession session,
) async {
  if (session.entries.isEmpty) return false;

  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('dialog.existing_entries_title'.tr()),
      content: Text(
        'dialog.existing_entries_desc'.tr(
          namedArgs: {'count': session.entries.length.toString()},
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: Text('common.cancel'.tr()),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('dialog.start_fresh'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('dialog.keep_segments'.tr()),
        ),
      ],
    ),
  );
}
