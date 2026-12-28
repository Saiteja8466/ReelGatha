import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/series_model.dart';

/// Displays transparent episode access and monetization rules for a series.
class MonetizationInfoCard extends StatelessWidget {
  const MonetizationInfoCard({
    super.key,
    required this.series,
    required this.onBrowseEpisodes,
  });

  final SeriesModel series;
  final VoidCallback onBrowseEpisodes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.charcoalCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.goldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: 8),
              Text(
                'Access & Pricing Guide',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _RuleRow(
            icon: Icons.lock_open_rounded,
            color: AppColors.success,
            title: 'Episodes 1–${series.freeEpisodesCount} Free',
            subtitle: 'Start watching immediately with no payment required.',
          ),
          const SizedBox(height: 10),
          _RuleRow(
            icon: Icons.ondemand_video_rounded,
            color: AppColors.goldBright,
            title: 'Rewarded Ad Unlock',
            subtitle:
                'Watch 1 ad to unlock 1 episode permanently (max ${AppConstants.maxRewardedAdsPerDay}/day, resets midnight IST).',
          ),
          const SizedBox(height: 10),
          _RuleRow(
            icon: Icons.workspace_premium_rounded,
            color: AppColors.gold,
            title: 'One-Time Series Unlock: ₹${series.seriesPriceInr}',
            subtitle:
                'Unlock all ${series.totalEpisodes} episodes permanently. Never auto-renews.',
          ),
          const SizedBox(height: 10),
          _RuleRow(
            icon: Icons.diamond_outlined,
            color: AppColors.textSecondary,
            title:
                'Optional Membership: ₹${AppConstants.monthlyMembershipPriceInr}/month',
            subtitle:
                'Ad-free viewing & premium access. Separate opt-in billing (Phase 5).',
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onBrowseEpisodes,
              icon: const Icon(Icons.view_list_rounded, size: 18),
              label: Text('Browse All ${series.totalEpisodes} Episodes'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
