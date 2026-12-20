import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';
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

// গ্যালারি থেকে প্রোফাইল ছবি বাছাইয়ের পেজ খোলে
Future<void> pickAvatar() async {
  final ctx = navKey.currentContext;
  if (ctx == null) return;
  await Navigator.push(
      ctx, MaterialPageRoute(builder: (_) => const AvatarPickerPage()));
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

class AvatarPickerPage extends StatefulWidget {
  const AvatarPickerPage({super.key});
  @override
  State<AvatarPickerPage> createState() => _AvatarPickerPageState();
}

class _AvatarPickerPageState extends State<AvatarPickerPage> {
  final List<AssetEntity> assets = [];
  AssetPathEntity? path;
  int page = 0;
  bool loading = false, more = true, denied = false, busy = false;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final ps = await noLock(() => PhotoManager.requestPermissionExtend());
    if (!ps.hasAccess) {
      if (mounted) setState(() => denied = true);
      return;
    }
    final paths = await PhotoManager.getAssetPathList(
        onlyAll: true, type: RequestType.image);
    if (paths.isEmpty) return;
    path = paths.first;
    loadMore();
  }

  Future<void> loadMore() async {
    if (loading || !more || path == null) return;
    loading = true;
    final l = await path!.getAssetListPaged(page: page, size: 120);
    page++;
    if (l.length < 120) more = false;
    if (mounted) setState(() => assets.addAll(l));
    loading = false;
  }

  Future<void> choose(AssetEntity a) async {
    setState(() => busy = true);
    try {
      final f = await a.originFile;
      if (f != null) {
        final old = Settings.avatar.value;
        final dest =
            '${Vault.root.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await f.copy(dest);
        if (old != null) {
          try {
            File(old).deleteSync();
          } catch (_) {}
        }
        Settings.avatar.value = dest;
        Settings.save();
      }
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    if (denied) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: ElevatedButton(
              onPressed: PhotoManager.openSetting,
              child: Text(tr(context, 'Allow permission in Settings'))),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Change photo'))),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) {
                  loadMore();
                }
                return false;
              },
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4, mainAxisSpacing: 2, crossAxisSpacing: 2),
                itemCount: assets.length,
                itemBuilder: (_, i) {
                  final a = assets[i];
                  return GestureDetector(
                    onTap: () => choose(a),
                    child: Image(
                      image: AssetEntityImageProvider(a,
                          isOriginal: false,
                          thumbnailSize: const ThumbnailSize.square(200)),
                      fit: BoxFit.cover,
                    ),
                  );
                },
              ),
            ),
    );
  }
}
