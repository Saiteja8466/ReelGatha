import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/widgets/guest_auth_prompt.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

/// Allows editing display name, phone number, and profile avatar color badge.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  static const List<Color> avatarAccents = <Color>[
    AppColors.goldBright,
    Color(0xFFE11D48),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFF8B5CF6),
  ];

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late int _avatarIndex;

  @override
  void initState() {
    super.initState();
    final user = widget.appState.userProfile;
    _nameController = TextEditingController(text: user.fullName);
    _phoneController = TextEditingController(text: user.phoneNumber ?? '');
    _avatarIndex = user.avatarIndex.clamp(
      0,
      EditProfileScreen.avatarAccents.length - 1,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.appState.isGuest) {
      final ok = await showGuestAuthPrompt(
        context,
        appState: widget.appState,
        feature: GuestRestrictedFeature.editProfile,
      );
      if (!ok || !mounted) return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.appState.updateUserProfile(
      fullName: _nameController.text,
      phoneNumber: _phoneController.text,
      avatarIndex: _avatarIndex,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile updated.')));
  }

  @override
  Widget build(BuildContext context) {
    final activeAccent = EditProfileScreen.avatarAccents[_avatarIndex];
    final previewInitial = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()[0].toUpperCase()
        : 'R';

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: activeAccent.withValues(alpha: 0.7),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: activeAccent.withValues(alpha: 0.18),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 40,
                          backgroundColor: activeAccent.withValues(alpha: 0.18),
                          child: Text(
                            previewInitial,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: activeAccent,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Wrap(
                        spacing: 12,
                        children: List<Widget>.generate(
                          EditProfileScreen.avatarAccents.length,
                          (i) {
                            final color = EditProfileScreen.avatarAccents[i];
                            final selected = _avatarIndex == i;
                            return GestureDetector(
                              onTap: () => setState(() => _avatarIndex = i),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected
                                        ? Colors.white
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _nameController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Display Name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) => (val?.trim().length ?? 0) < 2
                          ? 'Enter at least 2 characters'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number (+91 optional)',
                        prefixIcon: Icon(Icons.phone_android_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 22),
                    ElevatedButton(
                      onPressed: _save,
                      child: const Text('Save Changes'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
