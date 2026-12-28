import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';

enum LegalDocumentType { termsAndConditions, privacyPolicy }

/// Displays ReelGatha's Terms & Conditions or Privacy Policy clearly in-app.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.documentType});

  final LegalDocumentType documentType;

  @override
  Widget build(BuildContext context) {
    final isTerms = documentType == LegalDocumentType.termsAndConditions;
    final title = isTerms ? 'Terms & Conditions' : 'Privacy Policy';

    final sections = isTerms
        ? const <MapEntry<String, String>>[
            MapEntry(
              '1. Platform Usage',
              'ReelGatha provides vertical short-drama entertainment primarily for users in India. Account credentials must be kept confidential and never shared.',
            ),
            MapEntry(
              '2. Free & Paid Access Rules',
              'The first 6 episodes of each standard drama series are free. Additional episodes may be unlocked via optional rewarded ads (max 10/day resetting midnight IST), a ₹2 one-time series unlock, or an optional ₹699/month membership.',
            ),
            MapEntry(
              '3. Payments & Cancellation',
              'All Android digital purchases and optional monthly subscriptions are processed through Google Play Billing once enabled in Phase 5. Subscriptions disclose renewal dates clearly and can be cancelled anytime without penalty.',
            ),
            MapEntry(
              '4. Content Protection',
              'Streaming assets and ReelGatha originals may not be recorded, redistributed, or accessed using automated scraping tools.',
            ),
          ]
        : const <MapEntry<String, String>>[
            MapEntry(
              '1. Information We Collect',
              'We collect account identifiers (email or mobile number), language preferences, watchlist bookmarks, watch progress, and purchase verification tokens solely to deliver your streaming experience.',
            ),
            MapEntry(
              '2. Local & Cloud Storage',
              'During preview builds, preferences and watch history are saved locally on your device. Once connected to Supabase in Phase 3, private account data is protected by Row Level Security.',
            ),
            MapEntry(
              '3. Advertising & Reward Verification',
              'Optional rewarded ads will use Google AdMob with server-side verification to credit unlocked episodes accurately without exposing private payment records.',
            ),
            MapEntry(
              '4. Your Privacy Controls',
              'You can clear Watch History, disable personalized recommendations, or contact support@reelgatha.in to request account deletion anytime.',
            ),
          ];

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.goldSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.goldBorder),
            ),
            child: Text(
              'Effective Draft • ReelGatha India (INR)\nFinal legal review completes prior to Google Play Store release in Phase 8.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 16),
          for (final section in sections) ...[
            Text(section.key, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(section.value, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}
