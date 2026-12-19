import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';
import 'package:video_player/video_player.dart';

const _videoExt = ['mp4', 'mkv', 'mov', '3gp', 'webm', 'avi'];
bool _isVideo(String p) => _videoExt.contains(p.split('.').last.toLowerCase());
String _name(String p) => p.split('/').last;

Future<Directory> vaultDir() async {
  final d = await getApplicationDocumentsDirectory();
  final v = Directory('${d.path}/.vault');
  if (!v.existsSync()) v.createSync(recursive: true);
  return v;
}

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});
  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  List<File> files = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final d = await vaultDir();
    final l = d.listSync().whereType<File>().toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    setState(() => files = l);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Vault')),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Hide korun'),
          onPressed: () async {
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => const PickerPage()));
            load();
          },
        ),
        body: files.isEmpty
            ? const Center(child: Text('Kono file nai'))
            : GridView.builder(
                padding: const EdgeInsets.all(4),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4),
                itemCount: files.length,
                itemBuilder: (_, i) {
                  final f = files[i];
                  return GestureDetector(
                    onTap: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ViewerPage(file: f)));
                      load();
                    },
                    child: _isVideo(f.path)
                        ? Container(
                            color: Colors.black26,
                            child: const Center(
                                child: Icon(Icons.play_circle, size: 40)))
                        : Image.file(f,
                            fit: BoxFit.cover, cacheWidth: 300),
                  );
                },
              ),
      );
}

class ViewerPage extends StatelessWidget {
  final File file;
  const ViewerPage({super.key, required this.file});

  Future<void> restore(BuildContext context) async {
    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) return;
    final n = _name(file.path);
    final orig = n.contains('_') ? n.substring(n.indexOf('_') + 1) : n;
    if (_isVideo(file.path)) {
      await PhotoManager.editor.saveVideo(file, title: orig);
    } else {
      await PhotoManager.editor.saveImageWithPath(file.path, title: orig);
    }
    await file.delete();
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> remove(BuildContext context) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('Mukhe felben?'),
              content: const Text('Eta ar fire pabena.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Na')),
                TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Haa')),
              ],
            ));
    if (ok == true) {
      await file.delete();
      if (context.mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(actions: [
          IconButton(
              tooltip: 'Gallery te pathan',
              icon: const Icon(Icons.unarchive),
              onPressed: () => restore(context)),
          IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () => remove(context)),
        ]),
        body: Center(
          child: _isVideo(file.path)
              ? _VideoView(file: file)
              : InteractiveViewer(child: Image.file(file)),
        ),
      );
}

class _VideoView extends StatefulWidget {
  final File file;
  const _VideoView({required this.file});
  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  late VideoPlayerController c;
  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.file(widget.file)
      ..initialize().then((_) => setState(() {}));
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!c.value.isInitialized) return const CircularProgressIndicator();
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
        IconButton(
          iconSize: 48,
          icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow),
          onPressed: () => setState(
              () => c.value.isPlaying ? c.pause() : c.play()),
        ),
      ],
    );
  }
}

class PickerPage extends StatefulWidget {
  const PickerPage({super.key});
  @override
  State<PickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends State<PickerPage> {
  final List<AssetEntity> assets = [];
  final Set<AssetEntity> selected = {};
  AssetPathEntity? path;
  int page = 0;
  bool loading = false, more = true, denied = false, busy = false;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) {
      setState(() => denied = true);
      return;
    }
    final paths = await PhotoManager.getAssetPathList(
        onlyAll: true, type: RequestType.common);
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
    setState(() => assets.addAll(l));
    loading = false;
  }

  Future<void> hide() async {
    setState(() => busy = true);
    final dir = await vaultDir();
    final done = <String>[];
    for (final a in selected) {
      try {
        final f = await a.originFile;
        if (f == null) continue;
        final title = a.title ?? _name(f.path);
        final dest = File(
            '${dir.path}/${DateTime.now().microsecondsSinceEpoch}_$title');
        await f.copy(dest.path);
        if (dest.existsSync() && dest.lengthSync() == f.lengthSync()) {
          done.add(a.id);
        }
      } catch (_) {}
    }
    if (done.isNotEmpty) {
      await PhotoManager.editor.deleteWithIds(done);
    }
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
              child: const Text('Settings e permission din')),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('${selected.length} ti selected')),
      floatingActionButton: selected.isEmpty || busy
          ? null
          : FloatingActionButton.extended(
              onPressed: hide,
              icon: const Icon(Icons.lock),
              label: const Text('Hide')),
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
                  final sel = selected.contains(a);
                  return GestureDetector(
                    onTap: () => setState(
                        () => sel ? selected.remove(a) : selected.add(a)),
                    child: Stack(fit: StackFit.expand, children: [
                      Image(
                        image: AssetEntityImageProvider(a,
                            isOriginal: false,
                            thumbnailSize: const ThumbnailSize.square(200)),
                        fit: BoxFit.cover,
                      ),
                      if (a.type == AssetType.video)
                        const Positioned(
                            right: 4,
                            bottom: 4,
                            child: Icon(Icons.videocam, size: 18)),
                      if (sel)
                        Container(
                            color: Colors.black54,
                            child: const Icon(Icons.check_circle,
                                color: Colors.orange, size: 32)),
                    ]),
                  );
                },
              ),
            ),
    );
  }
}
