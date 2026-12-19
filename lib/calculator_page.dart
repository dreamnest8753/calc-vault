import 'package:flutter/material.dart';
import 'package:math_expressions/math_expressions.dart';
import 'main.dart';
import 'pin_service.dart';
import 'settings.dart';
import 'vault_page.dart';

const _green = Color(0xFF26C96F);
const _red = Color(0xFFE53935);

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});
  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String input = '';

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), duration: const Duration(seconds: 1)));

  Future<void> onEquals() async {
    if (RegExp(r'^\d{4}$').hasMatch(input) && await PinService.check(input)) {
      setState(() => input = '');
      if (!mounted) return;
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => const VaultHome()));
      return;
    }
    if (input.isEmpty) return;
    try {
      final exp = Parser().parse(input
          .replaceAll('×', '*')
          .replaceAll('÷', '/')
          .replaceAll('%', '/100'));
      final r = exp.evaluate(EvaluationType.REAL, ContextModel());
      if (r.isNaN || r.isInfinite) {
        _snack('Error');
        return;
      }
      setState(() => input = r == r.roundToDouble()
          ? r.toInt().toString()
          : double.parse(r.toStringAsFixed(8)).toString());
    } catch (_) {
      _snack('Error');
    }
  }

  // ডিসপ্লে অনেকক্ষণ চেপে ধরলে PIN ভুলে যাওয়ার অপশন
  Future<void> forgot() async {
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime(2000),
        firstDate: DateTime(1920),
        lastDate: DateTime.now(),
        helpText: tr(context, 'Enter date of birth'));
    if (d == null || !mounted) return;
    if (await PinService.checkDob(d)) {
      if (!mounted) return;
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => PinSetupPage(
                  askDob: false, onDone: () => Navigator.pop(context))));
    } else {
      _snack(tr(context, 'Date did not match'));
    }
  }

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

  Widget k(String t, {Color c = Colors.white, IconData? icon}) => Expanded(
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => tap(t),
          child: Center(
              child: icon != null
                  ? Icon(icon, color: c, size: 30)
                  : Text(t, style: TextStyle(fontSize: 30, color: c))),
        ),
      );

  Widget row(List<Widget> c) => Expanded(child: Row(children: c));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Expanded(
            flex: 1,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: forgot,
              child: Container(
                alignment: Alignment.bottomRight,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(input.isEmpty ? '0' : input,
                      style: const TextStyle(
                          fontSize: 64, color: Colors.white)),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Container(
              decoration: const BoxDecoration(
                  color: Color(0xFF1A1A1A),
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(24))),
              child: Column(children: [
                row([
                  k('C', c: _red),
                  k('÷', c: _green),
                  k('×', c: _green),
                  k('⌫', c: _green, icon: Icons.backspace_outlined),
                ]),
                row([k('7'), k('8'), k('9'), k('-', c: _green)]),
                row([k('4'), k('5'), k('6'), k('+', c: _green)]),
                Expanded(
                  flex: 2,
                  child: Row(children: [
                    Expanded(
                      flex: 3,
                      child: Column(children: [
                        row([k('1'), k('2'), k('3')]),
                        row([k('%'), k('0'), k('.')]),
                      ]),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Material(
                          color: _green,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => tap('='),
                            child: const Center(
                                child: Text('=',
                                    style: TextStyle(
                                        fontSize: 36, color: Colors.white))),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
