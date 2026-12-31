import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import 'glass.dart';

class SmsVerificationCard extends StatelessWidget {
  const SmsVerificationCard({
    super.key,
    required this.code,
    required this.body,
    required this.onCopy,
  });

  final String code;
  final String body;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return GlassSurface(
      blur: 0,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 16),
      radiusOverride: const BorderRadius.only(
        topLeft: Radius.circular(6),
        topRight: Radius.circular(22),
        bottomLeft: Radius.circular(22),
        bottomRight: Radius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 17, color: p.link),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  l10n.phoneSmsVerificationMessage,
                  style: TextStyle(
                    color: p.link,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.phoneSmsVerificationCode,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              code,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: p.text,
                height: 1.2,
                fontSize: 32,
                letterSpacing: 2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.textSecondary, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: Text(
                l10n.phoneSmsCopyCode,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: p.main,
                foregroundColor: p.onMain,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
