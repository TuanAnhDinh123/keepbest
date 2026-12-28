import 'package:keepbest/ui/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Giao diện tối dùng cho cả app.
ThemeData buildAppTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: AppColors.keep,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.keep,
        onPrimary: AppColors.onKeep,
        error: AppColors.delete,
        onError: AppColors.onDelete,
        surface: AppColors.background,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textMuted,
        surfaceContainerLow: AppColors.card,
        surfaceContainer: AppColors.card,
        surfaceContainerHigh: AppColors.card,
        surfaceContainerHighest: AppColors.cardHigh,
      );
  const buttonSize = Size(48, 48);
  return ThemeData(
    colorScheme: colors,
    fontFamily: 'BeVietnamPro',
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'BeVietnamPro',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.text,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: buttonSize),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        side: const BorderSide(color: AppColors.cardHigh),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.cardHigh,
      contentTextStyle: const TextStyle(
        fontFamily: 'BeVietnamPro',
        color: AppColors.text,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
