import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';
import 'vault_core.dart';
import 'settings.dart';
import 'player.dart';
import 'profile_page.dart';

// ---------------- Home ----------------
class VaultHome extends StatefulWidget {
  const VaultHome({super.key});
  @override
  State<VaultHome> createState() => _VaultHomeState();
}

class _VaultHomeState extends State<VaultHome> {
  Widget card(IconData icon, Color col, String title, String kind) => Card(
        margin: const EdgeInsets.symmetric(vertical: 8),
        child: ListTile(
          contentPadding: const EdgeInsets.all(20),
          leading: Icon(icon, size: 44, color: col),
          title: Text(tr(context, title), style: const TextStyle(fontSize: 22)),
          subtitle: Text('${Vault.count(kind)} ${tr(context, 'files')}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => BrowserPage(
                        dir: Vault.dir(kind), kind: kind, title: title)));
            setState(() {});
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: GestureDetector(
              onTap: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ProfilePage()));
                setState(() {});
              },
              child: ValueListenableBuilder<String>(
                valueListenable: Settings.name,
                builder: (_, n, __) => CircleAvatar(
                    child: Text(n.isEmpty
                        ? '?'
                        : String.fromCharCode(n.runes.first).toUpperCase())),
              ),
            ),
          ),
          title: const Text('Calculator Lock'),
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          card(Icons.photo_library, Colors.lightBlueAccent, 'Photos', 'photo'),
          card(Icons.video_library, Colors.orangeAccent, 'Videos', 'video'),
          card(Icons.backup, Colors.greenAccent, 'Backup', 'backup'),
        ]),
      );
}

// ---------------- Gallery save ----------------
Future<void> _save(File f, String orig, String? r) async {
  if (isVideo(f.path)) {
    await PhotoManager.editor.saveVideo(f, title: orig, relativePath: r);
  } else {
    await PhotoManager.editor
        .saveImageWithPath(f.path, title: orig, relativePath: r);
  }
}

Future<void> saveToGallery(File f, String orig, String? rel) async {
  final r = (rel == null || rel.isEmpty) ? null : rel;
  try {
    await _save(f, orig, r);
  } catch (_) {
    if (r != null) {
      await _save(f, orig, null);
    } else {
      rethrow;
    }
  }
}

// ---------------- Browser ----------------
class BrowserPage extends StatefulWidget {
  final Directory dir;
  final String kind; // photo, video, backup
  final String title;
  const BrowserPage(
      {super.key, required this.dir, required this.kind, required this.title});
  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  List<Directory> subs = [];
  List<File> files = [];
  final Set<String> sel = {};
  bool busy = false;
  bool get backup => widget.kind == 'backup';
  List<File> get picked => files.where((f) => sel.contains(f.path)).toList();

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    final l = widget.dir.listSync();
    subs = l.whereType<Directory>().toList()
      ..sort((a, b) => baseName(a.path).compareTo(baseName(b.path)));
    files = l.whereType<File>().toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    sel.removeWhere((p) => !files.any((f) => f.path == p));
    if (mounted) setState(() {});
  }

  void snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<bool> confirm(String t, String c) async =>
      await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text(tr(ctx, t)),
                  content: Text(tr(ctx, c)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(tr(ctx, 'No'))),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(tr(ctx, 'Yes'))),
                  ])) ==
      true;

  Future<void> unhide() async {
    setState(() => busy = true);
    int ok = 0;
    bool allowed = true;
    await noLock(() async {
      final ps = await PhotoManager.requestPermissionExtend();
      if (!ps.hasAccess) {
        allowed = false;
        return;
      }
      for (final f in picked) {
        final n = baseName(f.path);
        final m = Vault.meta[n] as Map?;
        try {
          await saveToGallery(
              f, (m?['orig'] ?? n) as String, m?['rel'] as String?);
          await f.delete();
          Vault.meta.remove(n);
          ok++;
        } catch (_) {}
      }
    });
    Vault.save();
    sel.clear();
    busy = false;
    load();
    if (!mounted) return;
    snack(allowed
        ? '$ok ${tr(context, 'files returned to gallery')}'
        : tr(context, 'Allow gallery permission'));
  }

  Future<void> toBackup() async {
    if (!await confirm('Delete?', 'Files will move to Backup.')) return;
    for (final f in picked) {
      final n = baseName(f.path);
      final m = Map<String, dynamic>.from((Vault.meta[n] as Map?) ?? {});
      m['home'] = Vault.rel(f.parent);
      Vault.meta[n] = m;
      await Vault.move(f, Vault.dir('backup'));
    }
    Vault.save();
    sel.clear();
    load();
  }

  Future<void> restore() async {
    for (final f in picked) {
      final n = baseName(f.path);
      final home = ((Vault.meta[n] as Map?)?['home'] as String?) ??
          (isVideo(f.path) ? 'video' : 'photo');
      await Vault.move(f, Directory('${Vault.root.path}/$home'));
    }
    sel.clear();
    load();
    if (mounted) snack(tr(context, 'Restored to original folder'));
  }

  Future<void> permDelete() async {
    if (!await confirm('Delete forever?', 'This cannot be undone.')) return;
    for (final f in picked) {
      await f.delete();
      Vault.meta.remove(baseName(f.path));
    }
    Vault.save();
    sel.clear();
    load();
  }

  Future<void> newFolder() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(tr(ctx, 'New folder')),
              content: TextField(
                  controller: c,
                  autofocus: true,
                  decoration:
                      InputDecoration(hintText: tr(ctx, 'Folder name'))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr(ctx, 'Cancel'))),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, c.text),
                    child: Text(tr(ctx, 'Create'))),
              ],
            ));
    final n = (name ?? '').replaceAll(RegExp(r'[/\\]'), '').trim();
    if (n.isEmpty) return;
    Directory('${widget.dir.path}/$n').createSync();
    load();
  }

  Future<void> delFolder(Directory d) async {
    if (d.listSync().isNotEmpty) {
      snack(tr(context, 'Folder is not empty, empty it first'));
      return;
    }
    if (await confirm('Delete folder?', baseName(d.path))) {
      d.deleteSync();
      load();
    }
  }

  Widget folderTile(Directory d) => GestureDetector(
        onTap: () async {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => BrowserPage(
                      dir: d, kind: widget.kind, title: baseName(d.path))));
          load();
        },
        onLongPress: () => delFolder(d),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.folder, size: 64, color: Colors.amber),
          Text(baseName(d.path), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );

  Widget fileTile(File f, int index) {
    final s = sel.contains(f.path);
    return GestureDetector(
      onTap: () async {
        if (sel.isNotEmpty) {
          setState(() => s ? sel.remove(f.path) : sel.add(f.path));
        } else {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => ViewerPage(files: files, index: index)));
        }
      },
      onLongPress: () =>
          setState(() => s ? sel.remove(f.path) : sel.add(f.path)),
      child: Stack(fit: StackFit.expand, children: [
        isVideo(f.path)
            ? Container(
                color: Colors.black26,
                child: const Center(child: Icon(Icons.play_circle, size: 40)))
            : Image.file(f, fit: BoxFit.cover, cacheWidth: 300),
        if (s)
          Container(
              color: Colors.black54,
              child: const Icon(Icons.check_circle,
                  color: Colors.orange, size: 32)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selecting = sel.isNotEmpty;
    final total = subs.length + files.length;
    return Scaffold(
      appBar: AppBar(
        leading: selecting
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(sel.clear))
            : null,
        title: Text(selecting
            ? '${sel.length} ${tr(context, 'selected')}'
            : tr(context, widget.title)),
        actions: selecting
            ? [
                IconButton(
                    tooltip: tr(context, 'Select all'),
                    icon: const Icon(Icons.select_all),
                    onPressed: () =>
                        setState(() => sel.addAll(files.map((f) => f.path)))),
                if (backup) ...[
                  IconButton(
                      tooltip: tr(context, 'Restore'),
                      icon: const Icon(Icons.restore),
                      onPressed: restore),
                  IconButton(
                      tooltip: tr(context, 'Permanent delete'),
                      icon: const Icon(Icons.delete_forever),
                      onPressed: permDelete),
                ] else ...[
                  IconButton(
                      tooltip: tr(context, 'Unhide'),
                      icon: const Icon(Icons.unarchive),
                      onPressed: unhide),
                  IconButton(
                      tooltip: tr(context, 'Delete'),
                      icon: const Icon(Icons.delete),
                      onPressed: toBackup),
                ],
              ]
            : [
                if (!backup)
                  IconButton(
                      tooltip: tr(context, 'New folder'),
                      icon: const Icon(Icons.create_new_folder),
                      onPressed: newFolder),
              ],
      ),
      floatingActionButton: (backup || selecting || busy)
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'Hide files')),
              onPressed: () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            PickerPage(kind: widget.kind, dir: widget.dir)));
                load();
              }),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : total == 0
              ? Center(child: Text(tr(context, 'Nothing here')))
              : GridView.builder(
                  padding: const EdgeInsets.all(4),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4),
                  itemCount: total,
                  itemBuilder: (_, i) => i < subs.length
                      ? folderTile(subs[i])
                      : fileTile(files[i - subs.length], i - subs.length),
                ),
    );
  }
}

// ---------------- Viewer ----------------
class ViewerPage extends StatelessWidget {
  final List<File> files;
  final int index;
  const ViewerPage({super.key, required this.files, required this.index});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: PageView.builder(
          controller: PageController(initialPage: index),
          itemCount: files.length,
          itemBuilder: (_, i) {
            final f = files[i];
            if (isVideo(f.path)) {
              return VideoPlayerView(key: ValueKey(f.path), file: f);
            }
            return Stack(children: [
              Positioned.fill(
                  child: InteractiveViewer(child: Image.file(f))),
              const SafeArea(
                  child: Align(
                      alignment: Alignment.topLeft,
                      child: BackButton(color: Colors.white))),
            ]);
          },
        ),
      );
}

// ---------------- Picker ----------------
class PickerPage extends StatefulWidget {
  final String kind;
  final Directory dir;
  const PickerPage({super.key, required this.kind, required this.dir});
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
    final ps = await noLock(() => PhotoManager.requestPermissionExtend());
    if (!ps.hasAccess) {
      if (mounted) setState(() => denied = true);
      return;
    }
    final paths = await PhotoManager.getAssetPathList(
        onlyAll: true,
        type: widget.kind == 'video' ? RequestType.video : RequestType.image);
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

  Future<void> hide() async {
    setState(() => busy = true);
    await noLock(() async {
      final done = <String>[];
      int i = 0;
      for (final a in selected) {
        i++;
        try {
          final f = await a.originFile;
          if (f == null) continue;
          final title = await a.titleAsync;
          final n = '${DateTime.now().microsecondsSinceEpoch}${i}_$title';
          final dest = File('${widget.dir.path}/$n');
          await f.copy(dest.path);
          if (dest.existsSync() && dest.lengthSync() == f.lengthSync()) {
            Vault.meta[n] = {
              'orig': title,
              'rel': a.relativePath,
              'home': Vault.rel(widget.dir),
            };
            done.add(a.id);
          }
        } catch (_) {}
      }
      Vault.save();
      if (done.isNotEmpty) {
        await PhotoManager.editor.deleteWithIds(done);
      }
    });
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
      appBar: AppBar(
          title: Text('${selected.length} ${tr(context, 'selected')}')),
      floatingActionButton: selected.isEmpty || busy
          ? null
          : FloatingActionButton.extended(
              onPressed: hide,
              icon: const Icon(Icons.lock),
              label: Text(tr(context, 'Hide'))),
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
}               icon: const Icon(Icons.delete),
                      onPressed: toBackup),
                ],
              ]
            : [
                if (!backup)
                  IconButton(
                      tooltip: 'নতুন ফোল্ডার',
                      icon: const Icon(Icons.create_new_folder),
                      onPressed: newFolder),
              ],
      ),
      floatingActionButton: (backup || selecting || busy)
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('হাইড করুন'),
              onPressed: () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            PickerPage(kind: widget.kind, dir: widget.dir)));
                load();
              }),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : total == 0
              ? const Center(child: Text('কিছু নেই'))
              : GridView.builder(
                  padding: const EdgeInsets.all(4),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4),
                  itemCount: total,
                  itemBuilder: (_, i) => i < subs.length
                      ? folderTile(subs[i])
                      : fileTile(files[i - subs.length], i - subs.length),
                ),
    );
  }
}

// ---------------- ভিউয়ার ----------------
class ViewerPage extends StatelessWidget {
  final List<File> files;
  final int index;
  const ViewerPage({super.key, required this.files, required this.index});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: PageView.builder(
          controller: PageController(initialPage: index),
          itemCount: files.length,
          itemBuilder: (_, i) {
            final f = files[i];
            return Center(
              child: isVideo(f.path)
                  ? _VideoView(key: ValueKey(f.path), file: f)
                  : InteractiveViewer(child: Image.file(f)),
            );
          },
        ),
      );
}

class _VideoView extends StatefulWidget {
  final File file;
  const _VideoView({super.key, required this.file});
  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  late VideoPlayerController c;
  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.file(widget.file)
      ..initialize().then((_) {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!c.value.isInitialized) return const CircularProgressIndicator();
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
      IconButton(
        iconSize: 48,
        icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow),
        onPressed: () =>
            setState(() => c.value.isPlaying ? c.pause() : c.play()),
      ),
    ]);
  }
}

// ---------------- গ্যালারি থেকে বাছাই করে হাইড ----------------
class PickerPage extends StatefulWidget {
  final String kind;
  final Directory dir;
  const PickerPage({super.key, required this.kind, required this.dir});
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
        onlyAll: true,
        type: widget.kind == 'video' ? RequestType.video : RequestType.image);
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

  Future<void> hide() async {
    setState(() => busy = true);
    final done = <String>[];
    int i = 0;
    for (final a in selected) {
      i++;
      try {
        final f = await a.originFile;
        if (f == null) continue;
        final title = await a.titleAsync;
        final n = '${DateTime.now().microsecondsSinceEpoch}${i}_$title';
        final dest = File('${widget.dir.path}/$n');
        await f.copy(dest.path);
        if (dest.existsSync() && dest.lengthSync() == f.lengthSync()) {
          Vault.meta[n] = {
            'orig': title,
            'rel': a.relativePath,
            'home': Vault.rel(widget.dir),
          };
          done.add(a.id);
        }
      } catch (_) {}
    }
    Vault.save();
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
              child: const Text('সেটিংসে পারমিশন দিন')),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('${selected.length} টি বাছাই')),
      floatingActionButton: selected.isEmpty || busy
          ? null
          : FloatingActionButton.extended(
              onPressed: hide,
              icon: const Icon(Icons.lock),
              label: const Text('হাইড')),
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
