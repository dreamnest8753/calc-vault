import 'package:flutter/material.dart';
import 'package:math_expressions/math_expressions.dart';
import 'pin_service.dart';
import 'vault_page.dart';

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});
  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String input = '';

  static const rows = [
    ['C', '⌫', '%', '÷'],
    ['7', '8', '9', '×'],
    ['4', '5', '6', '-'],
    ['1', '2', '3', '+'],
    ['0', '.', '='],
  ];

  Future<void> onEquals() async {
    if (RegExp(r'^\d{4}$').hasMatch(input) && await PinService.check(input)) {
      setState(() => input = '');
      if (!mounted) return;
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => const VaultPage()));
      return;
    }
    if (input.isEmpty) return;
    try {
      final exp = Parser().parse(input
          .replaceAll('×', '*')
          .replaceAll('÷', '/')
          .replaceAll('%', '/100'));
      final r = exp.evaluate(EvaluationType.REAL, ContextModel());
      String out;
      if (r.isNaN || r.isInfinite) {
        out = 'Error';
      } else if (r == r.roundToDouble()) {
        out = r.toInt().toString();
      } else {
        out = double.parse(r.toStringAsFixed(8)).toString();
      }
      setState(() => input = out == 'Error' ? '' : out);
      if (out == 'Error') _snack('Error');
    } catch (_) {
      _snack('Error');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 1)));

  void tap(String k) {
    if (k == '=') {
      onEquals();
      return;
    }
    setState(() {
      if (k == 'C') {
        input = '';
      } else if (k == '⌫') {
        if (input.isNotEmpty) input = input.substring(0, input.length - 1);
      } else {
        input += k;
      }
    });
  }

  bool isOp(String k) => ['÷', '×', '-', '+', '='].contains(k);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 2,
              child: Container(
                alignment: Alignment.bottomRight,
                padding: const EdgeInsets.all(24),
                child: FittedBox(
                  child: Text(input.isEmpty ? '0' : input,
                      style: const TextStyle(fontSize: 64)),
                ),
              ),
            ),
            Expanded(
              flex: 5,
              child: Column(
                children: rows
                    .map((r) => Expanded(
                          child: Row(
                            children: r
                                .map((k) => Expanded(
                                      flex: k == '0' ? 2 : 1,
                                      child: Padding(
                                        padding: const EdgeInsets.all(5),
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isOp(k)
                                                ? Colors.orange
                                                : Colors.grey.shade800,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(40)),
                                          ),
                                          onPressed: () => tap(k),
                                          child: Text(k,
                                              style: const TextStyle(fontSize: 28)),
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
