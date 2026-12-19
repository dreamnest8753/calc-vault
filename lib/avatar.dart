import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'settings.dart';
import 'vault_core.dart';

class ProfileAvatar extends StatelessWidget {
  final double radius;
  const ProfileAvatar({super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
        valueListenable: Settings.avatar,
        builder: (_, a, __) => ValueListenableBuilder<String>(
          valueListenable: Settings.name,
          builder: (_, n, __) {
            final has = a != null && File(a).existsSync();
            return CircleAvatar(
              radius: radius,
              backgroundImage: has ? FileImage(File(a)) : null,
              child: has
                  ? null
                  : Text(
                      n.isEmpty
                          ? '?'
                          : String.fromCharCode(n.runes.first).toUpperCase(),
                      style: TextStyle(fontSize: radius * 0.9)),
            );
          },
        ),
      );
}

Future<void> pickAvatar() async {
  final x = await noLock(() => ImagePicker().pickImage(
      source: ImageSource.gallery, maxWidth: 800, imageQuality: 85));
  if (x == null) return;
  final old = Settings.avatar.value;
  final dest =
      '${Vault.root.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
  await File(x.path).copy(dest);
  if (old != null) {
    try {
      File(old).deleteSync();
    } catch (_) {}
  }
  Settings.avatar.value = dest;
  Settings.save();
}

void removeAvatar() {
  final old = Settings.avatar.value;
  if (old != null) {
    try {
      File(old).deleteSync();
    } catch (_) {}
  }
  Settings.avatar.value = null;
  Settings.save();
}
