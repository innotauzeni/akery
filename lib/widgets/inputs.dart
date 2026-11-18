import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/currency.dart';

String centsToText(int cents) => (cents / 100).toStringAsFixed(2);

/// Money input: type "12.50", read it back with [Money.parse] (cents).
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.required = true,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        decoration: InputDecoration(labelText: label, prefixText: '${Money.symbol} '),
        validator: (v) {
          if ((v == null || v.trim().isEmpty)) return required ? 'Required' : null;
          return Money.parse(v) == null ? 'Enter a number' : null;
        },
      );
}

/// Whole-number input.
class IntField extends StatelessWidget {
  const IntField({
    super.key,
    required this.controller,
    required this.label,
    this.helper,
    this.onChanged,
    this.min = 0,
    this.required = true,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;
  final ValueChanged<String>? onChanged;
  final int min;
  final bool required;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, helperText: helper),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return required ? 'Required' : null;
          final n = int.tryParse(v);
          if (n == null) return 'Enter a number';
          if (n < min) return 'Must be at least $min';
          return null;
        },
      );
}

/// − [ 20 ] + stepper that stays in sync with typing.
class QtyStepper extends StatefulWidget {
  const QtyStepper({super.key, required this.value, required this.onChanged, this.min = 1});
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  State<QtyStepper> createState() => _QtyStepperState();
}

class _QtyStepperState extends State<QtyStepper> {
  late final TextEditingController _c = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(QtyStepper old) {
    super.didUpdateWidget(old);
    final typed = int.tryParse(_c.text);
    if (typed != widget.value) _c.text = '${widget.value}';
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(int v) => widget.onChanged(v < widget.min ? widget.min : v);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          IconButton.filledTonal(
              onPressed: () => _set(widget.value - 1), icon: const Icon(Icons.remove)),
          Expanded(
            child: TextField(
              controller: _c,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: Theme.of(context).textTheme.titleLarge,
              decoration: const InputDecoration(isDense: true),
              onChanged: (t) {
                final n = int.tryParse(t);
                if (n != null) widget.onChanged(n < widget.min ? widget.min : n);
              },
            ),
          ),
          IconButton.filledTonal(
              onPressed: () => _set(widget.value + 1), icon: const Icon(Icons.add)),
        ],
      );
}

/// Dispose controllers that belonged to a dialog or bottom sheet.
///
/// `await showDialog(...)` returns as soon as the dialog is popped, but its
/// closing animation is still running and still rebuilds the TextFields.
/// Disposing right away crashes ("controller used after being disposed"),
/// so wait until the animation has finished.
void disposeAfterRoute(Iterable<ChangeNotifier> items) {
  Future<void>.delayed(const Duration(milliseconds: 600), () {
    for (final i in items) {
      i.dispose();
    }
  });
}
