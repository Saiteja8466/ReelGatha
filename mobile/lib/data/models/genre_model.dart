import 'package:material_ui/material_ui.dart';

/// Represents a drama genre category (Romance, Mafia, Thriller, etc.).
class GenreModel {
  const GenreModel({
    required this.id,
    required this.slug,
    required this.nameEn,
    required this.nameTe,
    required this.nameHi,
    required this.icon,
    required this.accentColor,
  });

  final String id;
  final String slug;
  final String nameEn;
  final String nameTe;
  final String nameHi;
  final IconData icon;
  final Color accentColor;

  String localizedName(String languageCode) {
    return switch (languageCode) {
      'te' => nameTe,
      'hi' => nameHi,
      _ => nameEn,
    };
  }
}
