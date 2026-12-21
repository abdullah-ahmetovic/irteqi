import 'package:material_ui/material_ui.dart';

/// Boje i stilovi iz dizajna aplikacije (isti na desktopu i mobilnoj aplikaciji).
class AppColors {
  static const primary = Color(0xFF1F6F5C);
  static const primaryDark = Color(0xFF14463B);
  static const primary50 = Color(0xFFE8F3EF);
  static const primary100 = Color(0xFFCFE6DD);
  static const accent = Color(0xFFB8912B);
  static const accent50 = Color(0xFFF7F0DC);
  static const background = Color(0xFFF4F6F5);
  static const surface = Colors.white;
  static const border = Color(0xFFDDE3E0);
  static const borderStrong = Color(0xFFC5CEC9);
  static const text = Color(0xFF1E2B27);
  static const muted = Color(0xFF5F6E68);
  static const faint = Color(0xFF6F7E78);
  static const danger = Color(0xFFB91C1C);
  static const danger50 = Color(0xFFFEE2E2);
  static const warning = Color(0xFF9A3412);
  static const rowLine = Color(0xFFECF0EE);
}

class AppTheme {
  static const fontFamily = 'Inter';

  /// Font za kur'anski tekst.
  static const arabicFontFamily = 'Amiri';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      error: AppColors.danger,
      surface: AppColors.surface,
    );
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color, width: width),
        );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    const buttonText = TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 15);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 14);

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      visualDensity: VisualDensity.standard,
      textTheme: const TextTheme(
        bodyMedium: TextStyle(fontSize: 14, color: AppColors.text, height: 1.4, letterSpacing: 0),
        bodyLarge: TextStyle(fontSize: 14, color: AppColors.text, letterSpacing: 0),
        // Tekst odabrane stavke u padajućoj listi.
        titleMedium: TextStyle(fontSize: 14, color: AppColors.text, fontWeight: FontWeight.w400, letterSpacing: 0),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        hoverColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border(AppColors.borderStrong),
        enabledBorder: border(AppColors.borderStrong),
        disabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.primary, 1.5),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 1.5),
        hintStyle: const TextStyle(color: AppColors.faint, fontSize: 14),
        errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
        errorMaxLines: 3,
        helperMaxLines: 3,
        helperStyle: const TextStyle(color: AppColors.faint, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: buttonShape, textStyle: buttonText, padding: buttonPadding, minimumSize: const Size(0, 48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          textStyle: buttonText,
          padding: buttonPadding,
          minimumSize: const Size(0, 48),
          foregroundColor: AppColors.text,
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.borderStrong),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: buttonShape, textStyle: buttonText, foregroundColor: AppColors.primary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: AppColors.text,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: AppColors.border)),
        titleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 0,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.faint,
        selectedLabelStyle: TextStyle(fontFamily: fontFamily, fontSize: 11.5, fontWeight: FontWeight.w700),
        unselectedLabelStyle: TextStyle(fontFamily: fontFamily, fontSize: 11.5),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: const Color(0xFF1E2B27), borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: fontFamily),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: AppColors.primary,
        dividerColor: AppColors.border,
        labelStyle: TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 14),
        unselectedLabelStyle: TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w500, fontSize: 14),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
    );
  }
}
