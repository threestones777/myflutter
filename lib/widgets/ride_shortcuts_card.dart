import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/ride_shortcut.dart';
import 'app_toast.dart';
import 'glass.dart';

class RideShortcutsCard extends StatefulWidget {
  const RideShortcutsCard({super.key});

  @override
  State<RideShortcutsCard> createState() => _RideShortcutsCardState();
}

class _RideShortcutsCardState extends State<RideShortcutsCard> {
  bool _opening = false;

  Future<void> _open(RideShortcut ride) async {
    if (_opening) return;
    _opening = true;
    try {
      final opened = await ride.open();
      if (!mounted || opened) return;
      final l = AppLocalizations.of(context);
      AppToast.show(context, switch (ride) {
        RideShortcut.meituan => l.meituanBikeUnavailable,
        RideShortcut.hello => l.helloBikeUnavailable,
      });
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final l = AppLocalizations.of(context);
    return GlassSurface(
      borderRadius: 17,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              constraints.maxWidth <
              20 * MediaQuery.textScalerOf(context).scale(13);
          Widget entry(RideShortcut ride) {
            final meituan = ride == RideShortcut.meituan;
            final icon = CircleAvatar(
              radius: 16,
              backgroundColor: meituan
                  ? const Color(0xFFFFD84D)
                  : const Color(0xFF1478EF),
              foregroundColor: meituan ? const Color(0xFF432B08) : Colors.white,
              child: const Icon(Icons.pedal_bike_rounded, size: 23),
            );
            final label = Text(
              meituan ? l.meituanBike : l.helloBike,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            );
            return Expanded(
              child: InkWell(
                key: ValueKey('ride-${ride.name}'),
                onTap: () => _open(ride),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 4,
                  ),
                  child: stacked
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [icon, const SizedBox(height: 5), label],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            icon,
                            const SizedBox(width: 8),
                            Flexible(child: label),
                          ],
                        ),
                ),
              ),
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                entry(RideShortcut.meituan),
                VerticalDivider(
                  width: 1,
                  indent: 15,
                  endIndent: 15,
                  color: palette.hairline,
                ),
                entry(RideShortcut.hello),
              ],
            ),
          );
        },
      ),
    );
  }
}
