import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/shell/main_shell_screen.dart';

/// 6-digit OTP verification UI ready for Supabase Phone/Email OTP in Phase 3.
class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.appState,
    this.initialTarget = '+91 98765 43210',
    this.popOnSuccess = false,
  });

  final ReelGathaAppState appState;
  final String initialTarget;
  final bool popOnSuccess;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _targetController = TextEditingController();
  final _otpController = TextEditingController();
  int _resendCountdown = 30;
  Timer? _timer;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _targetController.text = widget.initialTarget;
    _startResendTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _targetController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _timer?.cancel();
    setState(() => _resendCountdown = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCountdown <= 1) {
        timer.cancel();
        setState(() => _resendCountdown = 0);
      } else {
        setState(() => _resendCountdown -= 1);
      }
    });
  }

  Future<void> _verify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _verifying = true);
    final ok = await widget.appState.authRepository.verifyOtp(
      destination: _targetController.text.trim(),
      otpCode: _otpController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _verifying = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a 6-digit OTP code.')),
      );
      return;
    }

    await widget.appState.signInPreview(
      email: '${_targetController.text.replaceAll(RegExp(r'\s+'), '')}@otp.preview.in',
      password: 'otp-preview-verified',
    );
    if (!mounted) return;

    if (widget.popOnSuccess) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => MainShellScreen(appState: widget.appState),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OTP Verification')),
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
                    Text(
                      'Verify with One-Time Passcode',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'UI Preview Mode: Real SMS/Email OTP verification connects via Supabase Auth in Phase 3.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _targetController,
                      decoration: const InputDecoration(
                        labelText: 'Mobile Number or Email',
                        prefixIcon: Icon(Icons.phone_android_rounded),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v?.trim().length ?? 0) < 6
                          ? 'Enter mobile number or email'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-Digit OTP Code',
                        hintText: '123456',
                        prefixIcon: Icon(Icons.pin_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final digits = (v ?? '').trim();
                        if (digits.length != 6 || int.tryParse(digits) == null) {
                          return 'Enter 6 numeric digits';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _verifying ? null : _verify,
                      child: Text(_verifying ? 'Verifying...' : 'Verify OTP'),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed:
                            _resendCountdown == 0 ? _startResendTimer : null,
                        child: Text(
                          _resendCountdown == 0
                              ? 'Resend OTP'
                              : 'Resend OTP in ${_resendCountdown}s',
                          style: const TextStyle(color: AppColors.goldBright),
                        ),
                      ),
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
