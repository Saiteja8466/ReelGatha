import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/data/models/genre_model.dart';

/// Horizontal interactive chip strip for ReelGatha's 10 drama categories.
class CategoryChipStrip extends StatelessWidget {
  const CategoryChipStrip({
    super.key,
    required this.genres,
    required this.selectedGenreId,
    required this.languageCode,
    required this.onGenreTap,
  });

  final List<GenreModel> genres;
  final String? selectedGenreId;
  final String languageCode;
  final ValueChanged<String?> onGenreTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: genres.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isAll = selectedGenreId == null;
            return FilterChip(
              selected: isAll,
              showCheckmark: false,
              label: const Text('All'),
              onSelected: (_) => onGenreTap(null),
              selectedColor: AppColors.goldSurface,
              side: BorderSide(
                color: isAll ? AppColors.goldBright : AppColors.borderSubtle,
              ),
              labelStyle: TextStyle(
                color: isAll ? AppColors.goldBright : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            );
          }

          final genre = genres[index - 1];
          final isSelected = selectedGenreId == genre.id;
          return FilterChip(
            selected: isSelected,
            showCheckmark: false,
            avatar: Icon(
              genre.icon,
              size: 16,
              color: isSelected ? AppColors.goldBright : genre.accentColor,
            ),
            label: Text(genre.localizedName(languageCode)),
            onSelected: (_) => onGenreTap(genre.id),
            selectedColor: AppColors.goldSurface,
            side: BorderSide(
              color: isSelected ? AppColors.goldBright : AppColors.borderSubtle,
            ),
            labelStyle: TextStyle(
              color: isSelected ? AppColors.goldBright : AppColors.textSecondary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            ),
          );
        },
      ),
    );
  }
}
