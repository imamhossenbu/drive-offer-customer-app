import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/api_service.dart';
import '../../core/app_state.dart';
import '../../core/constants.dart';
import '../../core/money.dart';
import '../../core/recharge.dart';
import '../../core/sound_service.dart';
import '../../core/widgets/operator_badge.dart';

/// Mobile recharge request paid from the wallet.
/// The number receives the entered amount; the wallet pays it minus the discount.
class RechargeScreen extends StatefulWidget {
  const RechargeScreen({super.key});

  @override
  State<RechargeScreen> createState() => _RechargeScreenState();
}

class _RechargeScreenState extends State<RechargeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();
  final _pinController = TextEditingController();

  String? _operatorId;
  bool _isLoading = false;
  bool _obscurePin = true;

  static const _prefixToCode = {
    '017': 'GP',
    '013': 'GP',
    '018': 'ROBI',
    '019': 'BANGLALINK',
    '014': 'BANGLALINK',
    '016': 'AIRTEL',
    '015': 'TELETALK',
  };

  @override
  void initState() {
    super.initState();
    // Get the latest discount rates set by the admin.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppState>().fetchServiceStatus();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _amountController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  String _opId(Map<String, dynamic> op) => (op['_id'] ?? op['id'] ?? '').toString();
  String _opCode(Map<String, dynamic> op) => (op['code'] ?? op['name'] ?? '').toString().toUpperCase();

  int get _amount => int.tryParse(_amountController.text.trim()) ?? 0;

  /// Poisha the wallet will pay, or null while the rates are not loaded yet.
  int? _debitPoisha(List<RechargeRule>? rules) =>
      rules == null ? null : _amount * 100 - rechargeDiscountPoisha(_amount, rules);

  bool _canPay(AppState app) {
    final debit = _debitPoisha(app.rechargeRules);
    // Rates unknown: let the server decide.
    return debit == null || (app.walletBalance * 100).round() >= debit;
  }

  /// Pre-select the operator from the number's prefix; the user can still change it.
  void _onPhoneChanged(String v) {
    if (v.length < 3) return;
    final code = _prefixToCode[v.substring(0, 3)];
    if (code == null) return;
    final ops = context.read<AppState>().operators;
    for (final op in ops) {
      final c = _opCode(op);
      if (c == code || (code == 'BANGLALINK' && c == 'BL')) {
        setState(() => _operatorId = _opId(op));
        return;
      }
    }
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    if (_operatorId == null || _operatorId!.isEmpty) {
      _toast(app.isBn ? 'অপারেটর বেছে নিন' : 'Select an operator');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    if (!_canPay(app)) {
      _toast(app.isBn ? 'পর্যাপ্ত ব্যালেন্স নেই! আগে ব্যালেন্স যোগ করুন।' : 'Insufficient balance! Please Add Money first.');
      return;
    }

    setState(() => _isLoading = true);
    SoundService.playTap();
    try {
      await CustomerApiService.instance.createRecharge(
        operatorId: _operatorId!,
        recipientPhone: _phoneController.text.trim(),
        amount: _amount,
        pin: _pinController.text.trim(),
      );
      if (!mounted) return;
      await app.fetchMe();
      await app.fetchOrders();
      if (!mounted) return;
      SoundService.playSuccess();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(app.isBn
              ? 'রিচার্জ রিকোয়েস্ট পাঠানো হয়েছে। অর্ডার হিস্ট্রিতে স্ট্যাটাস দেখুন।'
              : 'Recharge requested. Check status in My Orders.'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _toast(friendlyError(e, isBn: app.isBn));
    }
  }

  void _toast(String msg) {
    SoundService.playError();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isBn = app.isBn;
    final amount = _amount;
    final debit = _debitPoisha(app.rechargeRules);
    final enough = _canPay(app);

    return Scaffold(
      appBar: AppBar(title: Text(isBn ? 'মোবাইল রিচার্জ' : 'Mobile Recharge')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(isBn ? 'অপারেটর' : 'Operator',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: app.operators.map((op) {
                  final id = _opId(op);
                  final selected = id == _operatorId;
                  return ChoiceChip(
                    selected: selected,
                    onSelected: (_) => setState(() => _operatorId = id),
                    avatar: OperatorBadge(codeOrName: _opCode(op), size: 22),
                    label: Text((op['name'] ?? _opCode(op)).toString()),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(isBn ? 'মোবাইল নম্বর' : 'Mobile Number',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
                onChanged: _onPhoneChanged,
                decoration: const InputDecoration(
                  hintText: '01XXXXXXXXX',
                  prefixIcon: Icon(Icons.phone_android, color: AppColors.primary),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'মোবাইল নম্বর লিখুন';
                  if (v.trim().length != 11 || !v.trim().startsWith('01')) return '১১ ডিজিটের সঠিক মোবাইল নম্বর দিন';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text(isBn ? 'টাকার পরিমাণ' : 'Amount',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: '০',
                  prefixIcon: Icon(Icons.payments_outlined, color: AppColors.primary),
                  prefixText: '৳ ',
                ),
                validator: (_) {
                  if (_amount < rechargeMinBdt) return 'সর্বনিম্ন $rechargeMinBdt টাকা রিচার্জ করা যাবে';
                  if (_amount > rechargeMaxBdt) return 'সর্বোচ্চ $rechargeMaxBdt টাকা রিচার্জ করা যাবে';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.accentMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _row('নম্বরে যাবে', '$amount ৳', bold: true),
                    _row('ছাড়', debit == null ? '...' : '${formatBdt(poishaToBdt(amount * 100 - debit))} ৳'),
                    _row('Wallet থেকে কাটবে', debit == null ? '...' : '${formatBdt(poishaToBdt(debit))} ৳', bold: true),
                    const Divider(height: 16),
                    _row('আপনার ব্যালেন্স', '${formatBdt(app.walletBalance)} ৳',
                        color: enough ? AppColors.textPrimary : AppColors.error),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(isBn ? 'সিকিউরিটি পিন' : 'Security PIN',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                obscureText: _obscurePin,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                decoration: InputDecoration(
                  hintText: '****',
                  prefixIcon: const Icon(Icons.lock_outline, color: AppColors.primary),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePin ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePin = !_obscurePin),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().length < 4) ? 'সঠিক ৪-৮ ডিজিটের পিন নম্বর দিন।' : null,
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(isBn ? 'রিচার্জ করুন' : 'Recharge',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: color ?? AppColors.textPrimary)),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13,
                  fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                  color: color ?? AppColors.textPrimary)),
        ],
      ),
    );
  }
}
