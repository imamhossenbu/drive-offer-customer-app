import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import '../../core/api_service.dart';
import '../../core/app_state.dart';
import '../../core/auth_storage.dart';
import '../../core/constants.dart';
import '../../core/sound_service.dart';
import '../auth/login_screen.dart';
import '../wallet/transaction_history_screen.dart';
import '../../core/app_update_service.dart';
import '../../core/support_launcher.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  Timer? _progressTimer;
  final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  String _kycLabel(String status, bool isBn) {
    switch (status.toUpperCase()) {
      case 'VERIFIED':
        return isBn ? 'ভেরিফাইড' : 'Verified';
      case 'PENDING':
      case 'UNDER_REVIEW':
        return isBn ? 'যাচাই চলছে' : 'Under review';
      case 'REJECTED':
        return isBn ? 'বাতিল হয়েছে' : 'Rejected';
      default:
        return isBn ? 'সম্পন্ন হয়নি' : 'Not submitted';
    }
  }

  Future<void> _handlePickProfileImage(BuildContext context) async {
    final isBn = context.read<AppState>().isBn;
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.15;
    });

    // Simulate smooth progress ticks for visual percentage feedback
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (!mounted) return;
      setState(() {
        if (_uploadProgress < 0.88) {
          _uploadProgress += 0.08;
        }
      });
    });

    try {
      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        await CustomerApiService.instance.uploadProfileImage(bytes: bytes);
      } else {
        await CustomerApiService.instance.uploadProfileImage(path: picked.path);
      }

      _progressTimer?.cancel();
      if (!mounted) return;

      setState(() {
        _uploadProgress = 1.0;
      });

      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;

      await context.read<AppState>().fetchMe();
      setState(() {
        _isUploading = false;
        _uploadProgress = 0.0;
      });

      SoundService.playSuccess();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('প্রোফাইল ছবি সফলভাবে আপডেট হয়েছে!'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      _progressTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _uploadProgress = 0.0;
      });
      SoundService.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, isBn: isBn)),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    super.dispose();
  }

  void _showEditProfileDialog(BuildContext context, AppState app) {
    final nameCtrl = TextEditingController(text: app.userName);
    final phoneCtrl = TextEditingController(text: app.userPhone);
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.edit, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(app.isBn ? 'প্রোফাইল পরিবর্তন করুন' : 'Edit Profile', style: const TextStyle(fontSize: 18)),
              ],
            ),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: app.isBn ? 'আপনার নাম' : 'Full Name',
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? (app.isBn ? 'নাম লিখুন' : 'Enter name') : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: app.isBn ? 'মোবাইল নম্বর' : 'Phone Number',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        hintText: '01XXXXXXXXX',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return app.isBn ? 'মোবাইল নম্বর লিখুন' : 'Enter phone number';
                        }
                        final clean = v.trim().replaceAll(RegExp(r'[^0-9]'), '');
                        if (clean.length < 11) {
                          return app.isBn ? 'সঠিক ১১ ডিজিটের নম্বর দিন' : 'Enter valid 11-digit phone';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(app.isBn ? 'বাতিল' : 'Cancel')),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() => isLoading = true);
                        try {
                          await CustomerApiService.instance.updateMe(
                            name: nameCtrl.text.trim(),
                            phone: phoneCtrl.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          await context.read<AppState>().fetchMe();
                          Navigator.pop(ctx);
                          SoundService.playSuccess();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(app.isBn ? 'প্রোফাইল সফলভাবে আপডেট হয়েছে!' : 'Profile updated successfully!'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          SoundService.playError();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(friendlyError(e, isBn: app.isBn)), backgroundColor: AppColors.error),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                child: isLoading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(app.isBn ? 'সেভ করুন' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showChangePinDialog(BuildContext context) {
    final currentPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    final confirmPinCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    bool obscure = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final app = ctx.watch<AppState>();

          return AlertDialog(
            scrollable: true,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.lock_reset, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(app.isBn ? 'সিকিউরিটি পিন পরিবর্তন' : 'Change Security PIN', style: const TextStyle(fontSize: 18)),
              ],
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentPinCtrl,
                    keyboardType: TextInputType.number,
                    obscureText: obscure,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    decoration: InputDecoration(
                      labelText: app.isBn ? 'বর্তমান পিন' : 'Current PIN',
                      prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    ),
                    validator: (v) => v == null || v.isEmpty ? 'বর্তমান পিন দিন' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newPinCtrl,
                    keyboardType: TextInputType.number,
                    obscureText: obscure,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    decoration: InputDecoration(
                      labelText: app.isBn ? 'নতুন পিন (৪-৬ সংখ্যা)' : 'New PIN (4-6 Digits)',
                      prefixIcon: const Icon(Icons.key, size: 20),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'নতুন পিন দিন';
                      if (v.length < 4 || v.length > 6) return 'পিন ৪-৬ সংখ্যার হতে হবে';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmPinCtrl,
                    keyboardType: TextInputType.number,
                    obscureText: obscure,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    decoration: InputDecoration(
                      labelText: app.isBn ? 'নতুন পিন নিশ্চিত করুন' : 'Confirm New PIN',
                      prefixIcon: const Icon(Icons.check_circle_outline, size: 20),
                    ),
                    validator: (v) {
                      if (v != newPinCtrl.text) return 'পিন দুটি মিলছে না';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Checkbox(
                        value: !obscure,
                        activeColor: AppColors.primary,
                        onChanged: (val) => setDialogState(() => obscure = !(val ?? false)),
                      ),
                      Text(app.isBn ? 'পিন দেখুন' : 'Show PIN', style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(app.isBn ? 'বাতিল' : 'Cancel'),
              ),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() => isLoading = true);

                        try {
                          await CustomerApiService.instance.changePin(
                            currentPin: currentPinCtrl.text.trim(),
                            newPin: newPinCtrl.text.trim(),
                            confirmPin: confirmPinCtrl.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          SoundService.playSuccess();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(app.isBn ? 'পিন সফলভাবে পরিবর্তন হয়েছে!' : 'PIN changed successfully!'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          SoundService.playError();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(friendlyError(e, isBn: app.isBn)),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: isLoading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(app.isBn ? 'সংরক্ষণ করুন' : 'Save PIN'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showViewPinDialog(BuildContext context) async {
    final app = context.read<AppState>();
    SoundService.playTap();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('পিন লোড হচ্ছে...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final res = await CustomerApiService.instance.getPin();
      if (!mounted) return;
      Navigator.pop(context); // close loader

      final data = res['data'] ?? res;
      final pin = (data['pinCode'] ?? data['pin'] ?? '').toString();

      if (pin.isEmpty) {
        SoundService.playError();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(app.isBn ? 'কোনো পিন কোড পাওয়া যায়নি।' : 'No PIN code found.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      SoundService.playSuccess();
      bool obscurePin = false;

      showDialog(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (dialogCtx, setModalState) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.shield_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(app.isBn ? 'আপনার সিকিউরিটি পিন' : 'Your Security PIN', style: const TextStyle(fontSize: 18)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  app.isBn
                      ? 'এই পিনটি ড্রাইভ অফার অর্ডার এবং একাউন্ট সিকিউরিটিতে ব্যবহৃত হয়। এটি কারও সাথে শেয়ার করবেন না।'
                      : 'This PIN is used for placing orders and security. Never share it with anyone.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        obscurePin ? '••••' : pin.split('').join('   '),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        icon: Icon(
                          obscurePin ? Icons.visibility : Icons.visibility_off,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        onPressed: () {
                          setModalState(() {
                            obscurePin = !obscurePin;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: pin));
                    SoundService.playSuccess();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(app.isBn ? 'পিন কপি করা হয়েছে!' : 'PIN copied to clipboard!'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(app.isBn ? 'পিন কপি করুন' : 'Copy PIN'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(app.isBn ? 'ঠিক আছে' : 'OK'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // close loader
      SoundService.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, isBn: app.isBn)),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _handleLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('লগআউট নিশ্চিতকরণ'),
        content: const Text('আপনি কি নিশ্চিত যে একাউন্ট থেকে লগআউট করতে চান?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('না')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AppState>().logout();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('লগআউট', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _handleDeleteAccount(BuildContext context) {
    final app = context.read<AppState>();
    final bn = app.isBn;
    final pinCtrl = TextEditingController();
    String? error;
    bool busy = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> submit() async {
            setLocal(() {
              busy = true;
              error = null;
            });
            try {
              await CustomerApiService.instance.deleteAccount(pin: pinCtrl.text.trim());
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              await app.logout();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(bn ? 'আপনার অ্যাকাউন্ট মুছে ফেলা হয়েছে।' : 'Your account has been deleted.')),
              );
            } on ApiException catch (e) {
              setLocal(() {
                busy = false;
                error = e.message;
              });
            } catch (_) {
              setLocal(() {
                busy = false;
                error = bn ? 'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।' : 'Check your connection and try again.';
              });
            }
          }

          final balance = app.balance;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              bn ? 'অ্যাকাউন্ট মুছে ফেলবেন?' : 'Delete your account?',
              style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bn
                        ? 'আপনার নাম, মোবাইল নম্বর, ইমেইল, প্রোফাইল ছবি আর NID-এর তথ্য স্থায়ীভাবে মুছে যাবে। এটা আর ফেরানো যাবে না। হিসাবের জন্য লেনদেনের রেকর্ড আপনার নাম ছাড়া রাখা হবে।'
                        : 'Your name, phone, email, profile photo and NID details will be erased permanently. This cannot be undone. Transaction records are kept without your name.',
                    style: const TextStyle(fontSize: 13.5, height: 1.5),
                  ),
                  if (balance > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.error.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        bn
                            ? 'আপনার ওয়ালেটে ৳${balance.toStringAsFixed(2)} আছে। অ্যাকাউন্ট মুছলে এই টাকা আর ফেরত পাওয়া যাবে না। আগে খরচ করে নিন।'
                            : 'You have ৳${balance.toStringAsFixed(2)} in your wallet. It will be lost when the account is deleted. Spend it first.',
                        style: const TextStyle(fontSize: 13, color: AppColors.error, fontWeight: FontWeight.w600, height: 1.45),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: pinCtrl,
                    enabled: !busy,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setLocal(() => error = null),
                    decoration: InputDecoration(
                      labelText: bn ? 'নিশ্চিত করতে আপনার পিন দিন' : 'Enter your PIN to confirm',
                      counterText: '',
                      errorText: error,
                      errorMaxLines: 3,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(bn ? 'বাতিল' : 'Cancel'),
              ),
              ElevatedButton(
                onPressed: busy || pinCtrl.text.trim().length < 4 ? null : submit,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                child: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(bn ? 'মুছে ফেলুন' : 'Delete', style: const TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    ).whenComplete(pinCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    final rawAvatarUrl = app.user['profileImageUrl']?.toString() ??
        app.user['avatar']?.toString() ??
        app.user['profilePic']?.toString();

    final avatarUrl = (rawAvatarUrl != null && rawAvatarUrl.isNotEmpty) ? rawAvatarUrl : null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(
          app.isBn ? 'প্রোফাইল ও সেটিংস' : 'Profile & Settings',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // User Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      CircleAvatar(
                        radius: 46,
                        backgroundColor: AppColors.primary.withOpacity(0.12),
                        backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
                        child: avatarUrl == null
                            ? Text(
                                app.userName.isNotEmpty ? app.userName[0].toUpperCase() : 'U',
                                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: AppColors.primary),
                              )
                            : null,
                      ),
                      if (_isUploading)
                        Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            shape: BoxShape.circle,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 32,
                                height: 32,
                                child: CircularProgressIndicator(
                                  value: _uploadProgress,
                                  color: Colors.white,
                                  strokeWidth: 3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${(_uploadProgress * 100).toInt()}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (!_isUploading)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: () => _handlePickProfileImage(context),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.18),
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          app.userName.isNotEmpty ? app.userName : (app.isBn ? 'আপনার নাম যোগ করুন' : 'Add your name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _showEditProfileDialog(context, app),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: () => _showEditProfileDialog(context, app),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.phone_android, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            app.userPhone.isNotEmpty ? app.userPhone : (app.isBn ? 'ফোন নম্বর যোগ করুন' : 'Add phone number'),
                            style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit, size: 12, color: AppColors.primary),
                        ],
                      ),
                    ),
                  ),
                  if (app.userEmail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      app.userEmail,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 12),

                  // KYC Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: app.kycStatus == 'VERIFIED'
                          ? const Color(0xFFDCFCE7)
                          : (app.kycStatus == 'PENDING' ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2)),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: app.kycStatus == 'VERIFIED'
                            ? const Color(0xFF86EFAC)
                            : (app.kycStatus == 'PENDING' ? const Color(0xFFFDE68A) : const Color(0xFFFECACA)),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          app.kycStatus == 'VERIFIED'
                              ? Icons.verified
                              : (app.kycStatus == 'PENDING' ? Icons.hourglass_top : Icons.error_outline),
                          size: 16,
                          color: app.kycStatus == 'VERIFIED'
                              ? AppColors.success
                              : (app.kycStatus == 'PENDING' ? const Color(0xFFD97706) : AppColors.error),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${app.isBn ? 'কেওয়াইসি' : 'KYC'}: ${_kycLabel(app.kycStatus, app.isBn)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: app.kycStatus == 'VERIFIED'
                                ? AppColors.success
                                : (app.kycStatus == 'PENDING' ? const Color(0xFFD97706) : AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Settings List
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // View PIN
                  ListTile(
                    leading: const Icon(Icons.pin_outlined, color: AppColors.primary),
                    title: Text(app.isBn ? 'আমার সিকিউরিটি পিন দেখুন' : 'View My Security PIN'),
                    subtitle: Text(app.isBn ? 'আপনার বর্তমান একাউন্ট পিন কোড' : 'Check your current account PIN'),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                    onTap: () => _showViewPinDialog(context),
                  ),
                  const Divider(height: 1),

                  // Change PIN
                  ListTile(
                    leading: const Icon(Icons.lock_reset, color: AppColors.primary),
                    title: Text(app.isBn ? 'সিকিউরিটি পিন পরিবর্তন' : 'Change Security PIN'),
                    subtitle: Text(app.isBn ? 'লগইন ও অর্ডারের পিন বদলান' : 'Update login & transaction PIN'),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                    onTap: () => _showChangePinDialog(context),
                  ),
                  const Divider(height: 1),

                  // Ledger / Transactions
                  ListTile(
                    leading: const Icon(Icons.receipt_long, color: AppColors.primary),
                    title: Text(app.isBn ? 'লেনদেন হিস্ট্রি' : 'Transaction History'),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const TransactionHistoryScreen(initialTabIndex: 0)),
                      );
                    },
                  ),
                  const Divider(height: 1),

                  // Top-Up History (টপ-আপ হিস্ট্রি)
                  ListTile(
                    leading: const Icon(Icons.payments_outlined, color: Color(0xFF10B981)),
                    title: Text(app.isBn ? 'টপ-আপ হিস্ট্রি (Add Balance Records)' : 'Top-Up History'),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const TransactionHistoryScreen(initialTabIndex: 1)),
                      );
                    },
                  ),
                  const Divider(height: 1),

                  // Language
                  ListTile(
                    leading: const Icon(Icons.language, color: AppColors.primary),
                    title: Text(app.isBn ? 'ভাষা (Language)' : 'App Language'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        app.isBn ? 'বাংলা' : 'English',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 12),
                      ),
                    ),
                    onTap: () => app.toggleLanguage(),
                  ),
                  const Divider(height: 1),

                  // Support / Helpline
                  ListTile(
                    leading: const Icon(Icons.headset_mic_outlined, color: AppColors.primary),
                    title: Text(app.isBn ? 'কাস্টমার সাপোর্ট ও হেল্পলাইন' : 'Support Helpline'),
                    subtitle: Text(
                      app.whatsappSupport.isNotEmpty
                          ? 'WhatsApp: ${app.whatsappSupport}'
                          : (app.helplinePhone.isNotEmpty
                              ? 'Helpline: ${app.helplinePhone}'
                              : (app.isBn ? 'হোয়াটসঅ্যাপ, ফোন ও সোশ্যাল লিংক' : 'WhatsApp, Call & Social')),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                    onTap: () => SupportLauncher.showSupportModal(context, app),
                  ),
                  const Divider(height: 1),

                  // Check for App Updates (১-ক্লিক আপডেট)
                  ListTile(
                    leading: const Icon(Icons.system_update_rounded, color: AppColors.primary),
                    title: Text(app.isBn ? 'অ্যাপ আপডেট চেক করুন' : 'Check for Updates'),
                    subtitle: Text(app.isBn ? 'নতুন ভার্সন ও ফিচার ইনস্টল করুন' : 'Check & install latest APK version'),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                    onTap: () {
                      SoundService.playTap();
                      AppUpdateService.instance.checkForUpdate(context, isManualCheck: true);
                    },
                  ),
                  const Divider(height: 1),

                  // Logout
                  ListTile(
                    leading: const Icon(Icons.logout, color: AppColors.error),
                    title: Text(
                      app.isBn ? 'লগআউট করুন' : 'Logout',
                      style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
                    ),
                    onTap: () => _handleLogout(context),
                  ),
                  const Divider(height: 1),

                  // Delete account
                  ListTile(
                    leading: const Icon(Icons.delete_forever_outlined, color: AppColors.error),
                    title: Text(
                      app.isBn ? 'অ্যাকাউন্ট মুছে ফেলুন' : 'Delete Account',
                      style: const TextStyle(color: AppColors.error),
                    ),
                    subtitle: Text(app.isBn ? 'আপনার সব ব্যক্তিগত তথ্য স্থায়ীভাবে মুছে যাবে' : 'Permanently erase your personal data'),
                    onTap: () => _handleDeleteAccount(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // App Version
            FutureBuilder<PackageInfo>(
              future: _packageInfo,
              builder: (context, snap) {
                final info = snap.data;
                return Text(
                  info == null
                      ? AppConstants.appName
                      : '${AppConstants.appName} v${info.version} (${info.buildNumber})',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                );
              },
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
