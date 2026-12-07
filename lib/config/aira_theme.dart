import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AiraThemeType { dark, light, red, sunset }

final ValueNotifier<AiraThemeType> airaThemeNotifier =
    ValueNotifier<AiraThemeType>(AiraThemeType.dark);

class AiraThemePalette {
  final AiraThemeType type;
  final String key;
  final String label;
  final String subtitle;
  final Brightness brightness;
  final Color bg;
  final Color cardBg;
  final Color cardBorder;
  final Color glassStart;
  final Color glassEnd;
  final Color dockBg;
  final Color dockBorder;
  final Color chipBg;
  final Color inputBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent1;
  final Color accent2;
  final Color accent3;

  const AiraThemePalette({
    required this.type,
    required this.key,
    required this.label,
    required this.subtitle,
    required this.brightness,
    required this.bg,
    required this.cardBg,
    required this.cardBorder,
    required this.glassStart,
    required this.glassEnd,
    required this.dockBg,
    required this.dockBorder,
    required this.chipBg,
    required this.inputBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent1,
    required this.accent2,
    required this.accent3,
  });

  static const dark = AiraThemePalette(
    type: AiraThemeType.dark,
    key: 'dark',
    label: 'Obsidian Glass',
    subtitle: 'Deep space blue & neon indigo',
    brightness: Brightness.dark,
    bg: Color(0xFF070914),
    cardBg: Color(0x55141B3D),
    cardBorder: Color(0x4D5B8CFF),
    glassStart: Color(0x5A1B2654),
    glassEnd: Color(0x280F1733),
    dockBg: Color(0xAA0F1535),
    dockBorder: Color(0x665B8CFF),
    chipBg: Color(0x441A244E),
    inputBg: Color(0x44141B3D),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
    accent1: Color(0xFF5B8CFF),
    accent2: Color(0xFFA78BFA),
    accent3: Color(0xFF22D3EE),
  );

  static const light = AiraThemePalette(
    type: AiraThemeType.light,
    key: 'light',
    label: 'Pearl Glass',
    subtitle: 'Frosted crystal & royal sapphire',
    brightness: Brightness.light,
    bg: Color(0xFFEEF2F9),
    cardBg: Color(0xCCFFFFFF),
    cardBorder: Color(0xFFCBD5E1),
    glassStart: Color(0xF0FFFFFF),
    glassEnd: Color(0xB0FFFFFF),
    dockBg: Color(0xDDFFFFFF),
    dockBorder: Color(0xFFCBD5E1),
    chipBg: Color(0x88FFFFFF),
    inputBg: Color(0xCCFFFFFF),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    accent1: Color(0xFF2F6BFF),
    accent2: Color(0xFF8B5CF6),
    accent3: Color(0xFF06B6D4),
  );

  static const red = AiraThemePalette(
    type: AiraThemeType.red,
    key: 'red',
    label: 'Ruby Glass',
    subtitle: 'Crimson obsidian & ember glow',
    brightness: Brightness.dark,
    bg: Color(0xFF0E0307),
    cardBg: Color(0x552D0A13),
    cardBorder: Color(0x59FF4D5E),
    glassStart: Color(0x5A3A0F1A),
    glassEnd: Color(0x281A050D),
    dockBg: Color(0xAA24060E),
    dockBorder: Color(0x66FF4D5E),
    chipBg: Color(0x44380D17),
    inputBg: Color(0x442D0A13),
    textPrimary: Color(0xFFFFF1F2),
    textSecondary: Color(0xFFFDA4AF),
    textMuted: Color(0xFFBE727E),
    accent1: Color(0xFFFF4D5E),
    accent2: Color(0xFFFB7185),
    accent3: Color(0xFFF97316),
  );

  static const sunset = AiraThemePalette(
    type: AiraThemeType.sunset,
    key: 'sunset',
    label: 'Sunset Glass',
    subtitle: 'Warm peach glass & coral',
    brightness: Brightness.light,
    bg: Color(0xFFFFF0EA),
    cardBg: Color(0xCCFFFFFF),
    cardBorder: Color(0xFFFECDD3),
    glassStart: Color(0xF0FFFFFF),
    glassEnd: Color(0xB8FFF5F0),
    dockBg: Color(0xDDFFFFFF),
    dockBorder: Color(0xFFFECDD3),
    chipBg: Color(0x99FFFFFF),
    inputBg: Color(0xCCFFFFFF),
    textPrimary: Color(0xFF1E1B2E),
    textSecondary: Color(0xFF6B5B6E),
    textMuted: Color(0xFF9A849A),
    accent1: Color(0xFFFF6B4A),
    accent2: Color(0xFFEC4899),
    accent3: Color(0xFFF59E0B),
  );

  static AiraThemePalette of(AiraThemeType type) {
    switch (type) {
      case AiraThemeType.light:
        return light;
      case AiraThemeType.red:
        return red;
      case AiraThemeType.sunset:
        return sunset;
      case AiraThemeType.dark:
        return dark;
    }
  }

  static AiraThemeType fromKey(String? key) {
    switch (key) {
      case 'light':
        return AiraThemeType.light;
      case 'red':
        return AiraThemeType.red;
      case 'sunset':
        return AiraThemeType.sunset;
      default:
        return AiraThemeType.dark;
    }
  }

  static Future<void> loadSavedTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('aira_theme') ?? 'dark';
    airaThemeNotifier.value = fromKey(key);
  }

  static Future<void> setTheme(AiraThemeType type) async {
    airaThemeNotifier.value = type;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aira_theme', of(type).key);
    await prefs.setString(
      'themeMode',
      of(type).brightness == Brightness.dark ? 'dark' : 'light',
    );
  }

  ThemeData toThemeData() {
    final isDark = brightness == Brightness.dark;
    return ThemeData(
      brightness: brightness,
      primaryColor: accent1,
      scaffoldBackgroundColor: bg,
      useMaterial3: true,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: accent1,
        onPrimary: Colors.white,
        secondary: accent2,
        onSecondary: Colors.white,
        error: const Color(0xFFEF4444),
        onError: Colors.white,
        surface: cardBg,
        onSurface: textPrimary,
        surfaceContainerHighest: chipBg,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        iconTheme: IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: cardBorder, width: 1.1),
        ),
      ),
      dividerColor: cardBorder.withValues(alpha: isDark ? 0.35 : 0.6),
    );
  }
}

class LiquidGlassBackground extends StatelessWidget {
  final AiraThemePalette palette;
  final Widget child;

  const LiquidGlassBackground({
    super.key,
    required this.palette,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = palette.brightness == Brightness.dark;
    return Container(
      color: palette.bg,
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -70,
            child: _GlowBlob(
              size: 280,
              color: palette.accent1.withValues(alpha: isDark ? 0.24 : 0.16),
            ),
          ),
          Positioned(
            top: 220,
            left: -90,
            child: _GlowBlob(
              size: 260,
              color: palette.accent2.withValues(alpha: isDark ? 0.20 : 0.14),
            ),
          ),
          Positioned(
            bottom: -70,
            right: -50,
            child: _GlowBlob(
              size: 280,
              color: palette.accent3.withValues(alpha: isDark ? 0.18 : 0.13),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowBlob({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  final AiraThemePalette palette;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final VoidCallback? onTap;

  const GlassCard({
    super.key,
    required this.palette,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 22,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.glassStart, palette.glassEnd],
            ),
            border: Border.all(color: palette.cardBorder, width: 1.1),
          ),
          child: child,
        ),
      ),
    );

    if (onTap != null) {
      return Container(
        margin: margin,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(borderRadius),
            onTap: onTap,
            child: card,
          ),
        ),
      );
    }
    return Container(margin: margin, child: card);
  }
}

class GlassIconButton extends StatelessWidget {
  final AiraThemePalette palette;
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color? iconColor;

  const GlassIconButton({
    super.key,
    required this.palette,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.glassStart, palette.glassEnd],
            ),
            border: Border.all(color: palette.cardBorder, width: 1.0),
          ),
          child: Icon(icon, size: 20, color: iconColor ?? palette.textPrimary),
        ),
      ),
    );
  }
}
