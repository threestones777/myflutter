import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/mobile_data_plan.dart';
import '../services/phone_sms_service.dart';
import '../widgets/sheet_frame.dart';

class MobileDataSettings extends StatefulWidget {
  const MobileDataSettings({super.key, required this.plan, this.estimatedGb});

  final MobileDataPlan? plan;
  final double? estimatedGb;

  @override
  State<MobileDataSettings> createState() => _MobileDataSettingsState();
}

class _MobileDataSettingsState extends State<MobileDataSettings> {
  bool _edited = false;
  final _total = TextEditingController();
  final _remaining = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    if (plan == null) return;
    _total.text = MobileDataPlan.formatGb(plan.totalGb);
    if (!plan.fromMonthStart) {
      _remaining.text = MobileDataPlan.formatGb(
        widget.estimatedGb ?? plan.remainingGb,
      );
    }
  }

  // Android 只需设置套餐总量。剩余流量留空按月统计，手填则以该值校准。
  bool get _byUsage =>
      PhoneSmsService.isSupportedPlatform && _remaining.text.isEmpty;

  @override
  void dispose() {
    _total.dispose();
    _remaining.dispose();
    super.dispose();
  }

  MobileDataPlan? get _draft {
    // 直接保存原套餐时，不把当前估算余额再次当成新的校准值。
    if (!_edited && widget.plan != null) return widget.plan;
    final total = double.tryParse(_total.text.replaceAll(',', '.'));
    final remaining = _byUsage
        ? total
        : double.tryParse(_remaining.text.replaceAll(',', '.'));
    if (total == null ||
        remaining == null ||
        !MobileDataPlan.isValid(total, remaining)) {
      return null;
    }
    return MobileDataPlan(
      totalGb: total,
      remainingGb: remaining,
      updatedAt: DateTime.now(),
      fromMonthStart: _byUsage,
    );
  }

  Future<void> _save({bool clear = false}) async {
    final l = AppLocalizations.of(context);
    final draft = _draft;
    if (!clear && draft == null) {
      setState(() => _error = l.dataInvalid);
      return;
    }
    setState(() => _busy = true);
    try {
      if (clear) {
        await MobileDataPlan.clear();
      } else {
        await draft!.save();
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = l.dataSaveFailed;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l = AppLocalizations.of(context);

    Widget field(TextEditingController controller, String label) => TextField(
      key: ValueKey(
        controller == _total ? 'mobile-data-total' : 'mobile-data-remaining',
      ),
      controller: controller,
      enabled: !_busy,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: controller == _total
          ? TextInputAction.next
          : TextInputAction.done,
      inputFormatters: [
        TextInputFormatter.withFunction(
          (old, next) => RegExp(r'^\d{0,8}([.,]\d{0,3})?$').hasMatch(next.text)
              ? next
              : old,
        ),
      ],
      onChanged: (_) => setState(() {
        _edited = true;
        _error = null;
      }),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: controller == _remaining && _byUsage
            ? l.dataCalculated
            : null,
        suffixText: controller == _remaining && _byUsage ? null : 'GB',
        filled: true,
        fillColor: p.field,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: SheetFrame(
          title: l.dataTitle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: field(_total, l.dataTotal)),
                    const SizedBox(width: 12),
                    Expanded(child: field(_remaining, l.dataLeft)),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(color: p.danger, fontSize: 13),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.plan != null)
                      TextButton(
                        key: const ValueKey('mobile-data-clear'),
                        style: TextButton.styleFrom(foregroundColor: p.danger),
                        onPressed: _busy ? null : () => _save(clear: true),
                        child: Text(l.dataClear),
                      )
                    else
                      const SizedBox.shrink(),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          key: const ValueKey('mobile-data-cancel'),
                          style: TextButton.styleFrom(
                            foregroundColor: p.textSecondary,
                          ),
                          onPressed: _busy
                              ? null
                              : () => Navigator.pop(context),
                          child: Text(l.cancel),
                        ),
                        FilledButton(
                          key: const ValueKey('mobile-data-save'),
                          onPressed: _busy ? null : _save,
                          child: Text(l.dataSave),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
