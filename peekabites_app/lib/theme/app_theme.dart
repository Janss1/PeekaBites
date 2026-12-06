import 'package:material_ui/material_ui.dart';

/// PeekaBites visual tokens.
///
/// The palette is intentionally warm and restrained: a cream page, deep teal
/// for primary actions and headings, and soft blue-grey surfaces for food
/// imagery placeholders and selected chips.
abstract final class AppColors {
  static const background = Color(0xFFFBF8F3);
  static const surface = Color(0xFFFFFFFF);
  static const primary = Color(0xFF16425B);
  static const primaryDark = Color(0xFF0F3145);
  static const primarySoft = Color(0xFFE7EEF2);
  static const primarySoftStrong = Color(0xFFD6E4EC);
  static const ink = Color(0xFF1C2B31);
  static const muted = Color(0xFF6E7775);
  static const faint = Color(0xFF9AA3A1);
  static const border = Color(0xFFE7E1D6);
  static const danger = Color(0xFFB23A2E);
  static const dangerSoft = Color(0xFFF8E5E1);
  static const warning = Color(0xFF8A6214);
  static const warningSoft = Color(0xFFFBF0DA);
  static const success = Color(0xFF2F6B4F);
  static const successSoft = Color(0xFFE4F0E9);
}

abstract final class AppText {
  static const pageTitle = TextStyle(
    fontSize: 26,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: AppColors.primary,
  );

  static const sectionTitle = TextStyle(
    fontSize: 18,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: AppColors.ink,
  );

  static const cardTitle = TextStyle(
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );

  static const body = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: AppColors.ink,
  );

  static const muted = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: AppColors.muted,
  );

  static const small = TextStyle(
    fontSize: 12,
    height: 1.4,
    color: AppColors.muted,
  );

  static const label = TextStyle(
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
    color: AppColors.muted,
  );

  static const metric = TextStyle(
    fontSize: 40,
    height: 1.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.2,
    color: AppColors.primary,
  );

  static const metricSmall = TextStyle(
    fontSize: 18,
    height: 1.1,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const heroTitle = TextStyle(
    fontSize: 20,
    height: 1.25,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );

  static const heroBody = TextStyle(
    fontSize: 14,
    height: 1.4,
    color: Color(0xFFD7E4EA),
  );

  static const button = TextStyle(
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );
}

ThemeData buildAppTheme() {
  final baseTextTheme = ThemeData.light(useMaterial3: true).textTheme;
  final textTheme = baseTextTheme
      .copyWith(
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.small,
        titleLarge: AppText.sectionTitle,
        titleMedium: AppText.cardTitle,
        titleSmall: AppText.small.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        headlineMedium: AppText.pageTitle.copyWith(fontSize: 28),
        headlineSmall: AppText.pageTitle,
        labelLarge: AppText.button,
        labelMedium: AppText.small,
        labelSmall: AppText.label,
      )
      .apply(bodyColor: AppColors.ink, displayColor: AppColors.primary);

  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.primary,
        onPrimary: Colors.white,
        primaryContainer: AppColors.primarySoft,
        onPrimaryContainer: AppColors.primary,
        secondary: AppColors.primary,
        onSecondary: Colors.white,
        secondaryContainer: AppColors.primarySoft,
        onSecondaryContainer: AppColors.primary,
        surface: AppColors.background,
        onSurface: AppColors.ink,
        surfaceContainerHighest: AppColors.primarySoft,
        onSurfaceVariant: AppColors.muted,
        outline: AppColors.border,
        outlineVariant: AppColors.border,
        error: AppColors.danger,
        onError: Colors.white,
        errorContainer: AppColors.dangerSoft,
        onErrorContainer: AppColors.danger,
        shadow: Colors.black,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    textTheme: textTheme,
    visualDensity: VisualDensity.standard,
    iconTheme: const IconThemeData(color: AppColors.ink, size: 22),
    appBarTheme: const AppBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.primary,
      centerTitle: false,
      titleTextStyle: AppText.pageTitle,
      iconTheme: IconThemeData(color: AppColors.primary),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
      ),
      labelStyle: AppText.muted,
      floatingLabelStyle: AppText.small.copyWith(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: AppText.muted.copyWith(color: AppColors.faint),
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      errorStyle: AppText.small.copyWith(color: AppColors.danger),
      helperStyle: AppText.small,
      counterStyle: AppText.small,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.32),
        disabledForegroundColor: Colors.white.withValues(alpha: 0.8),
        elevation: 0,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: const StadiumBorder(),
        textStyle: AppText.button,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.35)),
        shape: const StadiumBorder(),
        textStyle: AppText.button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: AppText.button,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primary,
      secondarySelectedColor: AppColors.primarySoftStrong,
      disabledColor: AppColors.primarySoft,
      labelStyle: AppText.small.copyWith(
        color: AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: AppText.small.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
      side: const BorderSide(color: AppColors.border),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      showCheckmark: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: AppText.sectionTitle,
      contentTextStyle: AppText.body,
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.border,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.primary,
      contentTextStyle: AppText.body.copyWith(color: Colors.white),
      actionTextColor: AppColors.primarySoftStrong,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.primarySoft,
      circularTrackColor: AppColors.primarySoft,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.primary,
      selectionColor: AppColors.primarySoftStrong,
      selectionHandleColor: AppColors.primary,
    ),
  );
}
