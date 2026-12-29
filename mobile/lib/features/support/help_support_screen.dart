import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

/// FAQs and local preview support ticket submission matching `support_tickets`.
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descController = TextEditingController();
  String _category = 'playback';

  @override
  void dispose() {
    _subjectController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submitTicket() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.appState.submitSupportTicket(
      category: _category,
      subject: _subjectController.text,
      description: _descController.text,
    );
    _subjectController.clear();
    _descController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Support ticket saved locally (syncs to backend in Phase 3).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final tickets = widget.appState.supportTickets;

        return Scaffold(
          appBar: AppBar(title: const Text('Help & Support')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Frequently Asked Questions',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              const _FaqTile(
                question: 'How many episodes are free on ReelGatha?',
                answer:
                    'The first 6 episodes of every drama series are completely free with no payment required.',
              ),
              const _FaqTile(
                question: 'How do rewarded ad unlocks work?',
                answer:
                    'Watching one complete rewarded ad unlocks one episode permanently for your account. Up to 10 rewarded unlocks are allowed per day, resetting at midnight IST (Asia/Kolkata).',
              ),
              const _FaqTile(
                question: 'Does the ₹2 series pass start a subscription?',
                answer:
                    'No. The ₹2 series pass is a one-time payment unlocking all episodes of that series for 24 hours without recurring billing. After expiry, you can purchase another 24-hour pass.',
              ),
              const _FaqTile(
                question: 'Can I cancel the ₹699/month Premium Membership?',
                answer:
                    'Yes. Membership is completely optional and can be cancelled anytime via Google Play Subscriptions before your renewal date.',
              ),
              const SizedBox(height: 22),
              Text(
                'Contact Support',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.charcoalCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.goldBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email: support@reelgatha.in',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Support hours: 9:00 AM – 9:00 PM IST (India). Tickets submitted below sync directly once Supabase connects in Phase 3.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Submit a Support Request',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Form(
                key: _formKey,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.charcoalCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _category,
                        dropdownColor: AppColors.charcoalCard,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'playback',
                            child: Text('Video Playback'),
                          ),
                          DropdownMenuItem(
                            value: 'payment',
                            child: Text('Payments & Purchases'),
                          ),
                          DropdownMenuItem(
                            value: 'rewarded_ad',
                            child: Text('Rewarded Ads'),
                          ),
                          DropdownMenuItem(
                            value: 'account',
                            child: Text('Account & Language'),
                          ),
                          DropdownMenuItem(
                            value: 'other',
                            child: Text('Other'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _category = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _subjectController,
                        decoration: const InputDecoration(
                          labelText: 'Subject',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) => (val?.trim().length ?? 0) < 4
                            ? 'Enter a short subject'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Describe the issue',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) => (val?.trim().length ?? 0) < 10
                            ? 'Please provide at least 10 characters'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: _submitTicket,
                        child: const Text('Submit Support Ticket'),
                      ),
                    ],
                  ),
                ),
              ),
              if (tickets.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(
                  'Your Recent Tickets (${tickets.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final t in tickets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      tileColor: AppColors.charcoalCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.borderSubtle),
                      ),
                      title: Text(t.subject),
                      subtitle: Text('${t.id} • ${t.category} • ${t.status}'),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        backgroundColor: AppColors.charcoalCard,
        collapsedBackgroundColor: AppColors.charcoalCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        title: Text(question, style: Theme.of(context).textTheme.titleMedium),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: [
          Text(answer, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
