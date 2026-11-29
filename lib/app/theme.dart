import 'package:material_ui/material_ui.dart';

/// Thème Material 3 de l'application, clair et sombre.
abstract final class AppTheme {
  static const Color _seed = Colors.teal;

  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(centerTitle: false),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
      ),
      extensions: [
        brightness == Brightness.light ? AppColors.light : AppColors.dark,
      ],
    );
  }
}

/// Couleurs propres à l'application, absentes du [ColorScheme].
///
/// Seuls les revenus ont une couleur : les dépenses gardent celle du texte
/// (D6 de la phase 1.4). Le bleu `partial` sert au statut « Partiel » d'une
/// dette (D4 de la phase 2.5). Chaque couleur garde un contraste d'au moins
/// 4,5:1 sur la surface de son thème, y compris sur la teinte légère des
/// pastilles de statut.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({required this.income, required this.partial});

  static const light = AppColors(
    income: Color(0xFF1B7A37),
    partial: Color(0xFF1A5BB0),
  );
  static const dark = AppColors(
    income: Color(0xFF7BD88F),
    partial: Color(0xFF9EC5FF),
  );

  /// Couleur des montants positifs (revenus, totaux positifs).
  final Color income;

  /// Couleur du statut « partiellement remboursée ».
  final Color partial;

  /// Couleurs du thème courant (thème clair à défaut d'extension).
  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  @override
  AppColors copyWith({Color? income, Color? partial}) => AppColors(
    income: income ?? this.income,
    partial: partial ?? this.partial,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      income: Color.lerp(income, other.income, t)!,
      partial: Color.lerp(partial, other.partial, t)!,
    );
  }
}
