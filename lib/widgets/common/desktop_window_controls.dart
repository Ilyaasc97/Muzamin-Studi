import 'dart:io' show Platform, exit;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

/// أزرار التحكم بالنافذة (تصغير، تكبير/استعادة، إغلاق)
/// تدمج مباشرة في شريط التطبيق العلوي (AppBar) لإلغاء الازدواجية وتوفير المساحة
class DesktopWindowControls extends StatefulWidget {
  const DesktopWindowControls({super.key, this.height = 40});

  final double height;

  static bool get isSupported =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  State<DesktopWindowControls> createState() => _DesktopWindowControlsState();
}

class _DesktopWindowControlsState extends State<DesktopWindowControls>
    with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    if (DesktopWindowControls.isSupported) {
      windowManager.addListener(this);
      _syncMaximizedState();
    }
  }

  Future<void> _syncMaximizedState() async {
    try {
      final max = await windowManager.isMaximized();
      if (mounted && _isMaximized != max) {
        setState(() => _isMaximized = max);
      }
    } catch (_) {}
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  void onWindowResize() {
    _syncMaximizedState();
  }

  @override
  void dispose() {
    if (DesktopWindowControls.isSupported) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  Future<void> _minimize() async {
    try {
      await windowManager.minimize();
    } catch (_) {}
  }

  Future<void> _close() async {
    try {
      await windowManager.close();
    } catch (_) {
      exit(0);
    }
  }

  Future<void> _toggleMaximize() async {
    try {
      if (await windowManager.isMaximized()) {
        await windowManager.unmaximize();
        if (mounted) setState(() => _isMaximized = false);
      } else {
        await windowManager.maximize();
        if (mounted) setState(() => _isMaximized = true);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!DesktopWindowControls.isSupported) {
      return const SizedBox.shrink();
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _WindowControlButton(
            icon: Icons.remove_rounded,
            height: widget.height,
            onTap: _minimize,
          ),
          const SizedBox(width: 2),
          _WindowControlButton(
            icon: _isMaximized
                ? Icons.crop_16_9_rounded
                : Icons.crop_square_rounded,
            height: widget.height,
            onTap: _toggleMaximize,
          ),
          const SizedBox(width: 2),
          _WindowControlButton(
            icon: Icons.close_rounded,
            height: widget.height,
            isClose: true,
            onTap: _close,
          ),
        ],
      ),
    );
  }
}

class _WindowControlButton extends StatefulWidget {
  const _WindowControlButton({
    required this.icon,
    required this.height,
    required this.onTap,
    this.isClose = false,
  });

  final IconData icon;
  final double height;
  final VoidCallback onTap;
  final bool isClose;

  @override
  State<_WindowControlButton> createState() => _WindowControlButtonState();
}

class _WindowControlButtonState extends State<_WindowControlButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Color bg;
    Color iconColor;

    if (widget.isClose) {
      bg = _isHovered ? const Color(0xFFE81123) : Colors.transparent;
      iconColor = _isHovered ? Colors.white : scheme.onSurfaceVariant;
    } else {
      bg = _isHovered
          ? scheme.onSurface.withValues(alpha: 0.1)
          : Colors.transparent;
      iconColor = scheme.onSurfaceVariant;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 44,
          height: widget.height,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: Icon(widget.icon, size: 16, color: iconColor),
        ),
      ),
    );
  }
}

