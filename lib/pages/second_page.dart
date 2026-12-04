import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'language_provider.dart';

class SecondPage extends StatelessWidget {
  const SecondPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1c3c31),
        foregroundColor: Colors.white,
        title: Text(l10n.settings),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              margin: EdgeInsets.zero,
              color: Colors.white,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: ListTile(
                leading: Icon(
                  Icons.language,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(l10n.language),
                subtitle: Text(
                  locale.languageCode == 'zh' ? l10n.chinese : l10n.english,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showLanguageDialog(context, locale),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLanguageDialog(BuildContext context, Locale locale) async {
    var selection = locale;
    final result = await showDialog<Locale>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l10n = AppLocalizations.of(context);
          return AlertDialog(
            backgroundColor: Colors.white,
            title: Text(l10n.selectLanguage),
            content: RadioGroup<Locale>(
              groupValue: selection,
              onChanged: (value) {
                if (value != null) setDialogState(() => selection = value);
              },
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<Locale>(
                    value: Locale('zh'),
                    title: Text('中文'),
                    activeColor: Color(0xFF1c3c31),
                  ),
                  RadioListTile<Locale>(
                    value: Locale('en'),
                    title: Text('English'),
                    activeColor: Color(0xFF1c3c31),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, selection),
                child: Text(l10n.confirm),
              ),
            ],
          );
        },
      ),
    );
    if (result != null && context.mounted) {
      await context.read<LanguageProvider>().changeLanguage(result);
    }
  }
}
