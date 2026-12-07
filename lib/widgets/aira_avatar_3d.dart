import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class AiraAvatar3D extends StatefulWidget {
  final String state; // 'idle', 'listening', 'thinking', 'speaking'
  final double audioLevel;
  final VoidCallback? onTap;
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
    this.height = 240,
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
      ..setBackgroundColor(const Color(0xFF07070C))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _isLoaded = true;
            _syncState();
          },
        ),
      )
      ..loadFlutterAsset('assets/aira_avatar.html');
  }

  @override
  void didUpdateWidget(covariant AiraAvatar3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state ||
        oldWidget.ecoMode != widget.ecoMode ||
        oldWidget.phoneme != widget.phoneme ||
        (oldWidget.audioLevel - widget.audioLevel).abs() > 0.05) {
      _syncState();
    }
  }

  void _syncState() {
    if (!_isLoaded) return;
    _controller.runJavaScript("window.setAvatarState('${widget.state}');");
    _controller.runJavaScript(
        "window.setAudioLevel(${widget.audioLevel.toStringAsFixed(2)});");
    _controller.runJavaScript("window.setEcoMode(${widget.ecoMode});");
    _controller.runJavaScript("window.setLipSyncPhoneme('${widget.phoneme}');");
  }

  String _statusLabel() {
    switch (widget.state) {
      case 'listening':
        return 'Listening to Owner...';
      case 'thinking':
        return 'Jarvis Processing...';
      case 'speaking':
        return 'Speaking...';
      default:
        return 'Tap Aira to speak';
    }
  }

  Color _statusColor() {
    switch (widget.state) {
      case 'listening':
        return const Color(0xFF22D3EE);
      case 'thinking':
        return const Color(0xFFF59E0B);
      case 'speaking':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFF7C6CF0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _statusColor();
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        height: widget.height,
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: badgeColor.withValues(alpha: 0.45), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: badgeColor.withValues(alpha: 0.18),
              blurRadius: 18,
              spreadRadius: 1,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            WebViewWidget(controller: _controller),
            Positioned(
              left: 12,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.58),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Aira • ${_statusLabel()}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.privacyShield)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield, size: 11, color: Color(0xFF10B981)),
                          SizedBox(width: 3),
                          Text('Private', style: TextStyle(color: Colors.white, fontSize: 10)),
                        ],
                      ),
                    ),
                  if (widget.batteryLevel != null && widget.batteryLevel! >= 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF22D3EE).withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        '⚡ ${widget.batteryLevel}%',
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}