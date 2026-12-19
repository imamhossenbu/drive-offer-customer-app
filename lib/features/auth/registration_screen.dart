import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_service.dart';
import '../../core/app_state.dart';
import '../../core/constants.dart';
import '../../core/sound_service.dart';
import 'otp_verification_screen.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _pageController = PageController();
  int _currentStep = 0;
  bool _isLoading = false;

  // Step 1: Name, contact & security PIN
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePin = true;
  bool _obscureConfirmPin = true;

  // Step 2: Review & Agreement. Must be ticked by the customer, never pre-ticked.
  bool _agreedToTerms = false;
  final _termsTap = TapGestureRecognizer();
  final _privacyTap = TapGestureRecognizer();

  void _openLegal(String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _pageController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0 && !_formKey.currentState!.validate()) return;

    if (_currentStep < 1) {
      SoundService.playTap();
      setState(() => _currentStep++);
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      SoundService.playTap();
      setState(() => _currentStep--);
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goToStep(int stepIndex) {
    if (stepIndex >= 0 && stepIndex <= 1) {
      SoundService.playTap();
      setState(() => _currentStep = stepIndex);
      _pageController.animateToPage(
        stepIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _handleRegister() async {
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('এগোতে শর্তাবলি ও গোপনীয়তা নীতিতে টিক দিন। / Please accept the Terms and Privacy Policy.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    SoundService.playTap();

    try {
      final res = await CustomerApiService.instance.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        pin: _pinController.text.trim(),
      );

      final data = res['data'] ?? res;
      final registrationId = data['registrationId']?.toString() ?? '';
      final email = _emailController.text.trim();

      if (!mounted) return;
      setState(() => _isLoading = false);
      SoundService.playSuccess();

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            registrationId: registrationId,
            email: email,
            pin: _pinController.text.trim(),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      SoundService.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, isBn: context.read<AppState>().isBn)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          app.isBn ? 'নিবন্ধন' : 'Registration',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_currentStep > 0) {
              _prevStep();
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildStepperHeader(app),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildDetailsStep(app),
                  _buildReviewStep(app),
                ],
              ),
            ),
            _buildBottomNav(app),
          ],
        ),
      ),
    );
  }

  Widget _buildStepperHeader(AppState app) {
    final steps = [
      app.isBn ? 'তথ্য ও পিন' : 'Details & PIN',
      app.isBn ? 'রিভিউ ও নিশ্চিত' : 'Review',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: List.generate(steps.length, (index) {
          final isCompleted = _currentStep > index;
          final isActive = _currentStep == index;

          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (index < _currentStep) {
                        _goToStep(index);
                      }
                    },
                    child: Column(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCompleted
                                ? AppColors.accentGold
                                : (isActive ? Colors.white : Colors.white.withOpacity(0.3)),
                          ),
                          child: Center(
                            child: isCompleted
                                ? const Icon(Icons.check, size: 16, color: Colors.black87)
                                : Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: isActive ? AppColors.primary : Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          steps[index],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                            color: isActive ? Colors.white : Colors.white70,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                if (index < steps.length - 1)
                  Container(
                    width: 16,
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 18),
                    color: _currentStep > index ? AppColors.accentGold : Colors.white.withOpacity(0.3),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ── Step 1: Name, Contact & Security PIN ───────────────────────────────────
  Widget _buildDetailsStep(AppState app) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              app.isBn ? 'আপনার তথ্য ও সিকিউরিটি পিন' : 'Your Details & Security PIN',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              app.isBn
                  ? 'আপনার নাম, মোবাইল নম্বর, ইমেইল এবং ৪-৬ সংখ্যার সিকিউরিটি পিন দিন।'
                  : 'Enter your name, phone number, email and 4-6 digit numeric PIN.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 22),

            // Name
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: app.isBn ? 'পূর্ণ নাম' : 'Full Name',
                prefixIcon: const Icon(Icons.person_outline, color: AppColors.primary),
              ),
              validator: (v) => (v == null || v.trim().length < 2) ? 'নাম লিখুন' : null,
            ),
            const SizedBox(height: 16),

            // Phone
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration: InputDecoration(
                labelText: app.isBn ? 'মোবাইল নম্বর' : 'Mobile Phone Number',
                prefixIcon: const Icon(Icons.phone_android, color: AppColors.primary),
                hintText: '01XXXXXXXXX',
                helperText: app.isBn ? '১১ ডিজিটের বিডি মোবাইল নম্বর' : '11-digit BD mobile number',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'মোবাইল নম্বর দিন';
                final cleaned = v.trim();
                if (cleaned.length != 11 || !cleaned.startsWith('01')) return 'সঠিক ১১ ডিজিটের মোবাইল নম্বর দিন (০১...)';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Email
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: app.isBn ? 'ইমেইল এড্রেস' : 'Email Address',
                prefixIcon: const Icon(Icons.email_outlined, color: AppColors.primary),
                hintText: 'you@example.com',
                helperText: app.isBn ? 'ওটিপি কোড এই ইমেইলে যাবে' : 'OTP verification code will be sent here',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'ইমেইল এড্রেস দিন';
                if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) return 'সঠিক ইমেইল এড্রেস দিন';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // PIN
            TextFormField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              obscureText: _obscurePin,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: app.isBn ? 'নতুন পিন (৪-৬ সংখ্যা)' : 'New PIN (4-6 Digits)',
                prefixIcon: const Icon(Icons.lock_outline, color: AppColors.primary),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePin ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                  onPressed: () => setState(() => _obscurePin = !_obscurePin),
                ),
                hintText: '••••',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'পিন লিখুন';
                if (v.trim().length < 4 || v.trim().length > 6) return 'পিন ৪ থেকে ৬ সংখ্যার হতে হবে';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Confirm PIN
            TextFormField(
              controller: _confirmPinController,
              keyboardType: TextInputType.number,
              obscureText: _obscureConfirmPin,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: app.isBn ? 'পিন নিশ্চিত করুন' : 'Confirm PIN',
                prefixIcon: const Icon(Icons.lock_reset, color: AppColors.primary),
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirmPin ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                  onPressed: () => setState(() => _obscureConfirmPin = !_obscureConfirmPin),
                ),
                hintText: '••••',
              ),
              validator: (v) {
                if (v != _pinController.text) return 'পিন দুটি মিলছে না';
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 2: Final Summary & Review Screen ──────────────────────────────────
  Widget _buildReviewStep(AppState app) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primary.withOpacity(0.85)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.white,
                  child: Text(
                    _nameController.text.isNotEmpty ? _nameController.text[0].toUpperCase() : 'U',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _nameController.text.isEmpty ? 'Customer Name' : _nameController.text,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            app.isBn ? 'একাউন্ট তথ্যাবলী' : 'Account Summary',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          // Details List Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              children: [
                _buildReviewRow(
                  icon: Icons.phone_android,
                  label: app.isBn ? 'মোবাইল নম্বর' : 'Phone Number',
                  value: _phoneController.text,
                  onEdit: () => _goToStep(0),
                ),
                const Divider(height: 18),
                _buildReviewRow(
                  icon: Icons.email_outlined,
                  label: app.isBn ? 'ইমেইল এড্রেস' : 'Email Address',
                  value: _emailController.text,
                  onEdit: () => _goToStep(0),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Terms and Conditions
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _agreedToTerms,
            activeColor: AppColors.primary,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 12.5, color: AppColors.textBody),
                children: [
                  TextSpan(text: app.isBn ? 'আমি আলোকিত টেলিকমের ' : 'I agree to the '),
                  TextSpan(
                    text: app.isBn ? 'শর্তাবলি' : 'Terms',
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                    recognizer: _termsTap..onTap = () => _openLegal(AppConstants.termsUrl),
                  ),
                  TextSpan(text: app.isBn ? ' ও ' : ' and '),
                  TextSpan(
                    text: app.isBn ? 'গোপনীয়তা নীতি' : 'Privacy Policy',
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                    recognizer: _privacyTap..onTap = () => _openLegal(AppConstants.privacyPolicyUrl),
                  ),
                  TextSpan(text: app.isBn ? ' পড়ে মেনে নিচ্ছি।' : ' of Alokito Telecom.'),
                ],
              ),
            ),
            onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onEdit,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              Text(value.isEmpty ? '-' : value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
          onPressed: onEdit,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  // ── Bottom Navigation Action Bar ──────────────────────────────────────────
  Widget _buildBottomNav(AppState app) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_currentStep > 0) ...[
            OutlinedButton(
              onPressed: _isLoading ? null : _prevStep,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(app.isBn ? 'পূর্ববর্তী' : 'Back'),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      if (_currentStep == 1) {
                        _handleRegister();
                      } else {
                        _nextStep();
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 3,
                shadowColor: AppColors.primary.withOpacity(0.4),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          app.isBn ? 'প্রসেস করা হচ্ছে...' : 'Processing...',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            _currentStep == 1
                                ? (app.isBn ? 'তথ্য নিশ্চিত ও ওটিপি পাঠান' : 'Confirm & Send OTP')
                                : (app.isBn ? 'পরবর্তী ধাপ' : 'Continue'),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          _currentStep == 1 ? Icons.send_rounded : Icons.arrow_forward,
                          size: 18,
                          color: Colors.white,
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
