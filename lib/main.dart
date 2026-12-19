import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'pin_service.dart';
import 'calculator_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Calculator',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const Gate(),
      );
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool? has;
  @override
  void initState() {
    super.initState();
    PinService.hasPin().then((v) => setState(() => has = v));
  }

  @override
  Widget build(BuildContext context) {
    if (has == null) return const Scaffold();
    if (has!) return const CalculatorPage();
    return SetupPage(onDone: () => setState(() => has = true));
  }
}

class SetupPage extends StatefulWidget {
  final VoidCallback onDone;
  const SetupPage({super.key, required this.onDone});
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final c = TextEditingController();
  String? first;
  String msg = '';

  Future<void> next() async {
    if (c.text.length != 4) {
      setState(() => msg = '4 digit dite hobe');
      return;
    }
    if (first == null) {
      setState(() {
        first = c.text;
        c.clear();
        msg = '';
      });
    } else if (first == c.text) {
      await PinService.setPin(first!);
      widget.onDone();
    } else {
      setState(() {
        first = null;
        c.clear();
        msg = 'PIN mile nai, abar suru korun';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(first == null ? 'Notun 4 digit PIN din' : 'PIN abar likhun',
                    style: const TextStyle(fontSize: 20)),
                const SizedBox(height: 16),
                TextField(
                  controller: c,
                  obscureText: true,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(fontSize: 28, letterSpacing: 12),
                ),
                Text(msg, style: const TextStyle(color: Colors.redAccent)),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: next, child: const Text('Ok')),
              ],
            ),
          ),
        ),
      );
}
