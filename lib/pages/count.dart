// lib/pages/count.dart
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CountPage extends StatelessWidget {
  const CountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CounterState(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context).counterTitle),
        ),
        body: const Center(
          child: CounterDisplay(),
        ),
        floatingActionButton: const CounterButton(),
      ),
    );
  }
}

class CounterState extends ChangeNotifier {
  int _count = 0;

  int get count => _count;

  void increment() {
    _count++;
    notifyListeners();
  }

  void decrement() {
    _count--;
    notifyListeners();
  }
}

class CounterDisplay extends StatelessWidget {
  const CounterDisplay({super.key});

  @override
  Widget build(BuildContext context) {
    final counter = context.watch<CounterState>();
    return Text(
      AppLocalizations.of(context).counterValue(counter.count.toString()),
      style: Theme.of(context).textTheme.displayLarge,
    );
  }
}

class CounterButton extends StatelessWidget {
  const CounterButton({super.key});

  @override
  Widget build(BuildContext context) {
    final counter = context.read<CounterState>();
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        FloatingActionButton(
          heroTag: 'decrement',
          onPressed: counter.decrement,
          tooltip: l10n.counterDecrement,
          child: const Icon(Icons.remove),
        ),
        const SizedBox(width: 16),
        FloatingActionButton(
          heroTag: 'increment',
          onPressed: counter.increment,
          tooltip: l10n.counterIncrement,
          child: const Icon(Icons.add),
        ),
      ],
    );
  }
}
