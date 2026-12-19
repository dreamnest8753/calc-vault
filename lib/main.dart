import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'pin_service.dart';
import 'vault_core.dart';
import 'settings.dart';
import 'calculator_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Vault.init();
  Settings.load();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool left = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      if (Settings.lockOnLeave && !Settings.suspendLock) left = true;
    } else if (s == AppLifecycleState.resumed && left) {
      left = false;
      navKey.currentState?.popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: Settings.theme,
      builder: (_, tm, __) => ValueListenableBuilder<String>(
        valueListenable: Settings.lang,
        builder: (_, lg, __) => MaterialApp(
          navigatorKey: navKey,
          title: 'Calculator Lock',
          debugShowCheckedModeBanner: false,
          theme: ThemeData.light(useMaterial3: true),
          darkTheme: ThemeData.dark(useMaterial3: true),
          themeMode: tm,
          builder: (ctx, child) => LangScope(lang: lg, child: child!),
          home: const Gate(),
        ),
      ),
    );
  }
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
    return PinSetupPage(askDob: true, onDone: () => setState(() => has = true));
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
      setState(() => msg = tr(context, 'Enter a 4-digit PIN'));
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
        msg = tr(context, 'PINs did not match, start again');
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
        helpText: tr(context, 'Enter date of birth'));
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
        Text(tr(context, 'Enter date of birth'),
            style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 8),
        Text(tr(context, 'Use it to set a new PIN if you forget'),
            textAlign: TextAlign.center),
        const SizedBox(height: 20),
        OutlinedButton(
            onPressed: pickDob,
            child: Text(dob == null
                ? tr(context, 'Pick a date')
                : '${dob!.day}/${dob!.month}/${dob!.year}')),
        const SizedBox(height: 16),
        ElevatedButton(
            onPressed: dob == null ? null : finish,
            child: Text(tr(context, 'Save'))),
      ]);
    } else {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
            first == null
                ? tr(context, 'Enter a new 4-digit PIN')
                : tr(context, 'Enter PIN again'),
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
        ElevatedButton(onPressed: next, child: Text(tr(context, 'OK'))),
      ]);
    }
    return Scaffold(
        body: Center(
            child: Padding(padding: const EdgeInsets.all(32), child: body)));
  }
}
