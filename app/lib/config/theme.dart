import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/neon/neon.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:refena_flutter/refena_flutter.dart';

final _borderRadius = BorderRadius.circular(5);

/// The app has one look: neon light on a near black ground.
ThemeData getTheme({required bool isTv}) {
  final theme = _getNeonTheme();
  return isTv ? _withFocusRing(theme) : theme;
}

const _colorScheme = ColorScheme.dark(
  primary: Neon.cyan,
  onPrimary: Color(0xFF041417),
  primaryContainer: Color(0xFF0D3A42),
  onPrimaryContainer: Color(0xFFC9FBFF),
  secondary: Color(0xFF9D7BFF),
  onSecondary: Neon.ground,
  secondaryContainer: Color(0xFF1A1735),
  onSecondaryContainer: Neon.ink,
  tertiary: Color(0xFFFF3FA4),
  onTertiary: Neon.ground,
  error: Color(0xFFFF5470),
  onError: Color(0xFF1C0208),
  surface: Neon.ground,
  onSurface: Neon.ink,
  onSurfaceVariant: Neon.muted,
  surfaceContainerLowest: Neon.ground,
  surfaceContainerLow: Neon.bar,
  surfaceContainer: Neon.bar,
  surfaceContainerHigh: Neon.panel,
  surfaceContainerHighest: Neon.raised,
  outline: Color(0xFF4A4580),
  outlineVariant: Color(0xFF221F3F),
  inverseSurface: Neon.ink,
  onInverseSurface: Neon.ground,
  inversePrimary: Color(0xFF006874),
  surfaceTint: Colors.transparent,
);

ThemeData _getNeonTheme() {
  final inputBorder = OutlineInputBorder(
    borderSide: BorderSide(color: _colorScheme.secondaryContainer),
    borderRadius: _borderRadius,
  );
  const buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
  const buttonPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 8);

  // https://github.com/localsend/localsend/issues/52
  // The bundled fonts have no CJK glyphs.
  final cjkFont = switch (LocaleSettings.currentLocale) {
    AppLocale.ja => ('Yu Gothic UI', 'Noto Sans CJK JP'),
    AppLocale.ko => ('Malgun Gothic', 'Noto Sans CJK KR'),
    AppLocale.zhCn => ('Microsoft YaHei UI', 'Noto Sans CJK SC'),
    AppLocale.zhHk || AppLocale.zhTw => ('Microsoft JhengHei UI', 'Noto Sans CJK TC'),
    _ => null,
  };

  return ThemeData(
    colorScheme: _colorScheme,
    useMaterial3: true,
    // same density on all platforms so desktop matches mobile (defaults to compact on desktop)
    visualDensity: VisualDensity.standard,
    fontFamily: Neon.body,
    fontFamilyFallback: cjkFont == null ? null : [cjkFont.$1, cjkFont.$2],
    cardColor: Neon.panel,
    cardTheme: const CardThemeData(color: Neon.panel),
    appBarTheme: AppBarTheme(
      backgroundColor: Neon.ground,
      scrolledUnderElevation: 0,
      titleTextStyle: Neon.title(22, color: Neon.ink),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Neon.bar,
      indicatorColor: Neon.fill(Neon.cyan),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: states.contains(WidgetState.selected) ? Neon.cyan : Neon.muted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: states.contains(WidgetState.selected) ? Neon.cyan : Neon.muted),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Neon.bar,
      indicatorColor: Neon.fill(Neon.cyan),
      selectedIconTheme: const IconThemeData(color: Neon.cyan),
      unselectedIconTheme: const IconThemeData(color: Neon.muted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: _colorScheme.secondaryContainer,
      border: inputBorder,
      focusedBorder: inputBorder,
      enabledBorder: inputBorder,
      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: _colorScheme.secondaryContainer,
        foregroundColor: Neon.ink,
        padding: buttonPadding,
        shape: buttonShape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: buttonShape)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: buttonShape)),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(padding: buttonPadding, shape: buttonShape),
    ),
  );
}

Future<void> updateSystemOverlayStyle(BuildContext context) async {
  final brightness = Theme.of(context).brightness;
  await updateSystemOverlayStyleWithBrightness(brightness);
}

Future<void> updateSystemOverlayStyleWithBrightness(Brightness brightness) async {
  if (checkPlatform([TargetPlatform.android])) {
    // See https://github.com/flutter/flutter/issues/90098
    final darkMode = brightness == Brightness.dark;
    final androidSdkInt = RefenaScope.defaultRef.read(deviceInfoProvider).androidSdkInt ?? 0;
    final bool edgeToEdge = androidSdkInt >= 29;

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge); // ignore: unawaited_futures

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.light ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: edgeToEdge ? Colors.transparent : (darkMode ? Colors.black : Colors.white),
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: darkMode ? Brightness.light : Brightness.dark,
      ),
    );
  } else {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarBrightness: brightness, // iOS
        statusBarColor: Colors.transparent, // Not relevant to this issue
      ),
    );
  }
}

extension ThemeDataExt on ThemeData {
  /// This is the actual [cardColor] being used.
  Color get cardColorWithElevation {
    return ElevationOverlay.applySurfaceTint(cardColor, colorScheme.surfaceTint, 1);
  }
}

extension ColorSchemeExt on ColorScheme {
  Color get warning {
    return Neon.amber;
  }

  Color? get secondaryContainerIfDark {
    return brightness == Brightness.dark ? secondaryContainer : null;
  }

  Color? get onSecondaryContainerIfDark {
    return brightness == Brightness.dark ? onSecondaryContainer : null;
  }
}

extension InputDecorationThemeExt on InputDecorationThemeData {
  BorderRadius get borderRadius => _borderRadius;
}

/// A remote has no pointer, so the subtle default focus highlight is the only hint of where the user is.
/// The ring is drawn outside the focused element, so one color contrasts with the page behind every element.
BorderSide tvFocusRing(ColorScheme colorScheme) {
  return BorderSide(color: colorScheme.onSurface, width: 2, strokeAlign: BorderSide.strokeAlignOutside);
}

ThemeData _withFocusRing(ThemeData theme) {
  final ring = tvFocusRing(theme.colorScheme);

  ButtonStyle withRing(ButtonStyle? style) {
    final side = style?.side;
    return (style ?? const ButtonStyle()).copyWith(
      side: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.focused) ? ring : side?.resolve(states)),
    );
  }

  return theme.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(style: withRing(theme.elevatedButtonTheme.style)),
    filledButtonTheme: FilledButtonThemeData(style: withRing(theme.filledButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: withRing(theme.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: withRing(theme.textButtonTheme.style)),
    iconButtonTheme: IconButtonThemeData(style: withRing(theme.iconButtonTheme.style)),
  );
}
