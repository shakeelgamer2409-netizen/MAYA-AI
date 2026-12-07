import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../config/aira_theme.dart';

class AiraAvatar3D extends StatefulWidget {
  final String state; // 'idle', 'listening', 'thinking', 'speaking'
  final double audioLevel;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double height;
  final bool ecoMode;
  final bool privacyShield;
  final int? batteryLevel;
  final String phoneme;

  const AiraAvatar3D({
    super.key,
    required this.state,
    this.audioLevel = 0.0,
    this.onTap,
    this.onLongPress,
    this.height = 290,
    this.ecoMode = true,
    this.privacyShield = true,
    this.batteryLevel,
    this.phoneme = 'closed',
  });

  @override
  State<AiraAvatar3D> createState() => _AiraAvatar3DState();
}

class _AiraAvatar3DState extends State<AiraAvatar3D> {
  late final WebViewController _controller;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _isLoaded = true;
            _syncAll();
          },
        ),
      )
      ..loadFlutterAsset('assets/orb.html');

    airaThemeNotifier.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    airaThemeNotifier.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    _syncTheme();
  }

  @override
  void didUpdateWidget(covariant AiraAvatar3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _syncState();
    }
  }

  void _syncAll() {
    _syncTheme();
    _syncState();
  }

  void _syncTheme() {
    if (!_isLoaded) return;
    final themeKey = AiraThemePalette.of(airaThemeNotifier.value).key;
    _controller.runJavaScript(
      "if (window.JarvisOrb) window.JarvisOrb.setTheme('$themeKey');",
    );
  }

  void _syncState() {
    if (!_isLoaded) return;
    final state = widget.state;
    _controller.runJavaScript(
      "if (window.JarvisOrb) window.JarvisOrb.setState('$state');",
    );
  }

  Color _haloColor(AiraThemePalette palette) {
    switch (widget.state) {
      case 'listening':
        return palette.accent3;
      case 'thinking':
        return palette.accent2;
      case 'speaking':
        return palette.accent1;
      default:
        return palette.accent1;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AiraThemeType>(
      valueListenable: airaThemeNotifier,
      builder: (context, themeType, _) {
        final palette = AiraThemePalette.of(themeType);
        final haloColor = _haloColor(palette);
        final isActive = widget.state != 'idle';

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: SizedBox(
            height: widget.height,
            width: widget.height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Radial glow halo behind orb (matching Part 7 orbHalo)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  width: isActive ? widget.height * 0.92 : widget.height * 0.80,
                  height: isActive ? widget.height * 0.92 : widget.height * 0.80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        haloColor.withValues(alpha: isActive ? 0.32 : 0.18),
                        palette.accent2.withValues(alpha: isActive ? 0.14 : 0.06),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                // 3D Particle Orb WebView
                ClipOval(
                  child: SizedBox(
                    width: widget.height * 0.94,
                    height: widget.height * 0.94,
                    child: IgnorePointer(
                      child: WebViewWidget(controller: _controller),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
