import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

enum _PaymentAccount {
  primary(10000),
  reserve(5000);

  final double balance;
  const _PaymentAccount(this.balance);

  String label(AppLocalizations l10n) {
    final amount = NumberFormat.decimalPatternDigits(
      locale: l10n.localeName,
      decimalDigits: 2,
    ).format(balance);
    return switch (this) {
      _PaymentAccount.primary => l10n.rechargePrimaryAccount(amount),
      _PaymentAccount.reserve => l10n.rechargeReserveAccount(amount),
    };
  }
}

enum _RechargeAccount {
  vip,
  standard,
  promotion;

  String label(AppLocalizations l10n) => switch (this) {
    _RechargeAccount.vip => l10n.rechargeVipAccount,
    _RechargeAccount.standard => l10n.rechargeStandardAccount,
    _RechargeAccount.promotion => l10n.rechargePromotionAccount,
  };
}

class RechargeFormPage extends StatefulWidget {
  const RechargeFormPage({super.key});

  @override
  State<RechargeFormPage> createState() => _RechargeFormPageState();
}

class _RechargeFormPageState extends State<RechargeFormPage> {
  bool _active = false;
  _PaymentAccount? _selectedPaymentAccount = _PaymentAccount.primary;
  _RechargeAccount? _selectedRechargeAccount = _RechargeAccount.vip;
  String _rechargeAmount = '';
  String _receivedAmount = '';
  final double _conversionRate = 1.1; // 转换费率
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  Locale? _locale;
  bool _hasValidationErrors = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (_locale != locale && _hasValidationErrors) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _hasValidationErrors = !_formKey.currentState!.validate();
      });
    }
    _locale = locale;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      child: Container(
        color: Color(0xFFffffff),
        // height: 500,
        child: Padding(
          padding: const EdgeInsets.all(30.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 扣款账户下拉选择
                DropdownButtonFormField<_PaymentAccount>(
                  decoration: InputDecoration(
                    labelText: l10n.rechargePayment,
                    border: const OutlineInputBorder(),
                  ),
                  isExpanded: true,
                  initialValue: _selectedPaymentAccount,
                  items: _PaymentAccount.values.map((account) {
                    return DropdownMenuItem(
                      value: account,
                      child: Text(account.label(l10n)),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedPaymentAccount = value;
                      _updateReceivedAmount();
                    });
                  },
                  validator: (value) {
                    if (value == null) {
                      return l10n.rechargeSelectPayment;
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // 充值专户下拉选择
                DropdownButtonFormField<_RechargeAccount>(
                  decoration: InputDecoration(
                    labelText: l10n.rechargeDestination,
                    border: const OutlineInputBorder(),
                  ),
                  isExpanded: true,
                  initialValue: _selectedRechargeAccount,
                  items: _RechargeAccount.values.map((account) {
                    return DropdownMenuItem(
                      value: account,
                      child: Text(account.label(l10n)),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedRechargeAccount = value;
                    });
                  },
                  validator: (value) {
                    if (value == null) {
                      return l10n.rechargeSelectDestination;
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // 充值金额输入
                TextFormField(
                  decoration: InputDecoration(
                    labelText: l10n.rechargeAmount,
                    hintText: l10n.rechargeEnterAmount,
                    border: const OutlineInputBorder(),
                    suffixText: l10n.rechargeCurrency,
                  ),
                  controller: TextEditingController(text: _rechargeAmount),
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    setState(() {
                      _rechargeAmount = value;
                      _updateReceivedAmount();
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return l10n.rechargeEnterAmount;
                    }
                    final amount = double.tryParse(value);
                    if (amount == null) {
                      return l10n.rechargeInvalidNumber;
                    }
                    if (amount <= 0) {
                      return l10n.rechargePositiveAmount;
                    }
                    if (_selectedPaymentAccount != null &&
                        amount > _selectedPaymentAccount!.balance) {
                      return l10n.rechargeExceedsBalance;
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // 到账金额显示
                TextFormField(
                  decoration: InputDecoration(
                    labelText: l10n.rechargeReceived,
                    border: const OutlineInputBorder(),
                    suffixText: l10n.rechargeCurrency,
                    filled: true,
                    enabled: false,
                  ),
                  controller: TextEditingController(text: _receivedAmount),
                  keyboardType: TextInputType.number,
                ),

                const SizedBox(height: 24),

                // 按钮行
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _submitForm,
                        child: Text(l10n.rechargeSubmit),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _fillMaxAmount,
                        child: Text(l10n.rechargeUseBalance),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 50),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _active = !_active;
                    });
                  },
                  child: Text(l10n.rechargeToggle),
                ),
                Text(_active ? l10n.rechargeActive : l10n.rechargeFailed),
                Switch(
                  value: _active, //当前状态
                  onChanged: (value) {
                    //重新构建页面
                    setState(() {
                      _active = value;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 更新到账金额
  void _updateReceivedAmount() {
    if (_rechargeAmount.isEmpty) {
      setState(() {
        _receivedAmount = '';
      });
      return;
    }

    final amount = double.tryParse(_rechargeAmount);
    if (amount != null) {
      setState(() {
        _receivedAmount = (amount / _conversionRate).toStringAsFixed(2);
      });
    }
  }

  // 全部充值
  void _fillMaxAmount() {
    final l10n = AppLocalizations.of(context);
    if (_selectedPaymentAccount == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.rechargeSelectPaymentFirst)));
      return;
    }

    setState(() {
      _rechargeAmount = _selectedPaymentAccount!.balance.toStringAsFixed(2);
      _updateReceivedAmount();
    });
  }

  // 提交表单
  void _submitForm() {
    _hasValidationErrors = !_formKey.currentState!.validate();
    if (!_hasValidationErrors) {
      // 表单验证通过，执行充值操作
      showDialog(
        context: context,
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(l10n.rechargeConfirmTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.rechargePaymentSummary(
                    _selectedPaymentAccount!.label(l10n),
                  ),
                ),
                Text(
                  l10n.rechargeDestinationSummary(
                    _selectedRechargeAccount!.label(l10n),
                  ),
                ),
                Text(l10n.rechargeAmountSummary(_rechargeAmount)),
                Text(l10n.rechargeReceivedSummary(_receivedAmount)),
                const SizedBox(height: 16),
                Text(l10n.rechargeConfirmQuestion),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(l10n.rechargeSuccess)));
                },
                child: Text(l10n.confirm),
              ),
            ],
          );
        },
      );
    }
  }
}
