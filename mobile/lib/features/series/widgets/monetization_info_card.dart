import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/models/account_models.dart';
import 'package:reelgatha/data/models/series_model.dart';

/// Displays transparent episode access and monetization rules for a series.
class MonetizationInfoCard extends StatelessWidget {
  const MonetizationInfoCard({
    super.key,
    required this.series,
    required this.onBrowseEpisodes,
    this.activeSeriesPass,
    this.hasActiveMembership = false,
  });

  final SeriesModel series;
  final VoidCallback onBrowseEpisodes;
  final SeriesPassModel? activeSeriesPass;
  final bool hasActiveMembership;

  String _formatRemaining(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes % 60;
    return '${hours}h ${mins}m left';
  }

  @override
  Widget build(BuildContext context) {
    final passRemaining = activeSeriesPass?.remainingAt(DateTime.now());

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
              Expanded(
                child: Text(
                  'Access & Pricing Guide',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (hasActiveMembership)
                _StatusPill(label: 'MEMBER ACTIVE', color: AppColors.goldBright)
              else if (passRemaining != null && passRemaining > Duration.zero)
                _StatusPill(
                  label: '24H PASS • ${_formatRemaining(passRemaining)}',
                  color: AppColors.success,
                ),
            ],
          ),
          const SizedBox(height: 12),
          _RuleRow(
            icon: Icons.lock_open_rounded,
            color: AppColors.success,
            title: 'Episodes 1–${series.freeEpisodesCount} Free',
            subtitle:
                'Watch free without login or payment on every published series.',
          ),
          const SizedBox(height: 10),
          _RuleRow(
            icon: Icons.workspace_premium_rounded,
            color: AppColors.gold,
            title: '₹${series.seriesPriceInr} Series Pass (24 Hours)',
            subtitle:
                'One-time payment unlocks all ${series.totalEpisodes} episodes in this series for 24 hours. No recurring billing; buy again after expiry.',
          ),
          const SizedBox(height: 10),
          _RuleRow(
            icon: Icons.ondemand_video_rounded,
            color: AppColors.goldBright,
            title: 'Rewarded Ad Unlock',
            subtitle:
                '1 verified ad unlocks 1 eligible episode (max ${AppConstants.maxRewardedAdsPerDay}/day, resets midnight IST).',
          ),
          const SizedBox(height: 10),
          _RuleRow(
            icon: Icons.diamond_outlined,
            color: AppColors.textSecondary,
            title:
                'Optional Membership: ₹${AppConstants.monthlyMembershipPriceInr}/month',
            subtitle:
                'Ad-free viewing & all eligible premium episodes across all series. Separate opt-in plan; cancel anytime.',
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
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
