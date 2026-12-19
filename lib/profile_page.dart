import 'package:flutter/material.dart';
import 'avatar.dart';
import 'main.dart';
import 'pin_service.dart';
import 'settings.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> editName() async {
    final c = TextEditingController(text: Settings.name.value);
    final n = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(tr(ctx, 'Your name')),
              content: TextField(controller: c, autofocus: true, maxLength: 24),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr(ctx, 'Cancel'))),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, c.text.trim()),
                    child: Text(tr(ctx, 'Save'))),
              ],
            ));
    if (n != null && n.isNotEmpty) {
      Settings.name.value = n;
      Settings.save();
    }
  }

  Future<void> changeDob() async {
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime(2000),
        firstDate: DateTime(1920),
        lastDate: DateTime.now(),
        helpText: tr(context, 'Enter date of birth'));
    if (d == null) return;
    await PinService.setDob(d);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Date of birth updated'))));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Profile'))),
      body: ListView(children: [
        const SizedBox(height: 24),
        Column(children: [
          GestureDetector(
            onTap: pickAvatar,
            child: Stack(children: [
              const ProfileAvatar(radius: 52),
              const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                      radius: 16, child: Icon(Icons.camera_alt, size: 18))),
            ]),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<String>(
            valueListenable: Settings.name,
            builder: (_, n, __) =>
                Text(n, style: const TextStyle(fontSize: 22)),
          ),
        ]),
        const SizedBox(height: 16),
        ListTile(
            leading: const Icon(Icons.photo_camera),
            title: Text(tr(context, 'Change photo')),
            onTap: pickAvatar),
        ListTile(
            leading: const Icon(Icons.hide_image),
            title: Text(tr(context, 'Remove photo')),
            onTap: removeAvatar),
        ListTile(
            leading: const Icon(Icons.edit),
            title: Text(tr(context, 'Edit name')),
            onTap: editName),
        SwitchListTile(
          secondary: const Icon(Icons.dark_mode),
          title: Text(tr(context, 'Dark mode')),
          value: Settings.theme.value == ThemeMode.dark,
          onChanged: (on) {
            Settings.theme.value = on ? ThemeMode.dark : ThemeMode.light;
            Settings.save();
            setState(() {});
          },
        ),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(tr(context, 'Language')),
          trailing: DropdownButton<String>(
            value: Settings.lang.value,
            items: const [
              DropdownMenuItem(value: 'en', child: Text('English')),
              DropdownMenuItem(value: 'bn', child: Text('বাংলা')),
            ],
            onChanged: (v) {
              if (v == null) return;
              Settings.lang.value = v;
              Settings.save();
              setState(() {});
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.lock_clock),
          title: Text(tr(context, 'Lock when leaving the app')),
          subtitle: Text(tr(context, 'Ask for PIN again after switching apps')),
          value: Settings.lockOnLeave,
          onChanged: (on) {
            Settings.lockOnLeave = on;
            Settings.save();
            setState(() {});
          },
        ),
        ListTile(
          leading: const Icon(Icons.pin),
          title: Text(tr(context, 'Change PIN')),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => PinSetupPage(
                      askDob: false, onDone: () => Navigator.pop(context)))),
        ),
        ListTile(
            leading: const Icon(Icons.cake),
            title: Text(tr(context, 'Change date of birth')),
            onTap: changeDob),
      ]),
    );
  }
}
