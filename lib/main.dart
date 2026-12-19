import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'pin_service.dart';
import 'vault_core.dart';
import 'calculator_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Vault.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Calculator Lock',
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
    return PinSetupPage(
        askDob: true, onDone: () => setState(() => has = true));
  }
}

class PinSetupPage extends StatefulWidget {
  final bool askDob;
  final VoidCallback onDone;
  const PinSetupPage({super.key, required this.askDob, required this.onDone});
  @override
  State<PinSetupPage> createState() => _PinSetupPageState();
}

class _PinSetupPageState extends State<PinSetupPage> {
  final c = TextEditingController();
  String? first;
  bool pinOk = false;
  DateTime? dob;
  String msg = '';

  Future<void> next() async {
    if (c.text.length != 4) {
      setState(() => msg = '৪ ডিজিটের PIN দিন');
      return;
    }
    if (first == null) {
      setState(() {
        first = c.text;
        c.clear();
        msg = '';
      });
      return;
    }
    if (first != c.text) {
      setState(() {
        first = null;
        c.clear();
        msg = 'PIN মেলেনি, আবার শুরু করুন';
      });
      return;
    }
    if (widget.askDob) {
      setState(() {
        pinOk = true;
        msg = '';
      });
    } else {
      await finish();
    }
  }

  Future<void> pickDob() async {
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime(2000),
        firstDate: DateTime(1920),
        lastDate: DateTime.now(),
        helpText: 'আপনার জন্ম তারিখ');
    if (d != null) setState(() => dob = d);
  }

  Future<void> finish() async {
    await PinService.setPin(first!);
    if (widget.askDob && dob != null) await PinService.setDob(dob!);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (pinOk) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('জন্ম তারিখ দিন', style: TextStyle(fontSize: 20)),
        const SizedBox(height: 8),
        const Text('PIN ভুলে গেলে এটা দিয়ে নতুন PIN সেট করবেন',
            textAlign: TextAlign.center),
        const SizedBox(height: 20),
        OutlinedButton(
            onPressed: pickDob,
            child: Text(dob == null
                ? 'তারিখ বাছাই করুন'
                : '${dob!.day}/${dob!.month}/${dob!.year}')),
        const SizedBox(height: 16),
        ElevatedButton(
            onPressed: dob == null ? null : finish,
            child: const Text('সেভ করুন')),
      ]);
    } else {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(first == null ? 'নতুন ৪ ডিজিটের PIN দিন' : 'PIN আবার লিখুন',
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
        ElevatedButton(onPressed: next, child: const Text('ঠিক আছে')),
      ]);
    }
    return Scaffold(
        body: Center(
            child: Padding(padding: const EdgeInsets.all(32), child: body)));
  }
}
