import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

String _fmt(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

class VideoPlayerView extends StatefulWidget {
  final File file;
  const VideoPlayerView({super.key, required this.file});
  @override
  State<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<VideoPlayerView> {
  late final VideoPlayerController c;
  bool ready = false, show = true, fs = false, boost = false;
  double speed = 1.0;
  String flash = '';
  Timer? hideT, flashT;
  Offset tapPos = Offset.zero;

  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.file(widget.file);
    c.addListener(() {
      if (mounted) setState(() {});
    });
    c.initialize().then((_) {
      if (!mounted) return;
      setState(() => ready = true);
      c.play();
      arm();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    hideT?.cancel();
    flashT?.cancel();
    c.dispose();
    if (fs) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void arm() {
    hideT?.cancel();
    hideT = Timer(const Duration(seconds: 3), () {
      if (mounted && c.value.isPlaying) setState(() => show = false);
    });
  }

  void toggleShow() {
    setState(() => show = !show);
    if (show) arm();
  }

  Future<void> playPause() async {
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (c.value.position >= c.value.duration) {
        await c.seekTo(Duration.zero);
      }
      await c.play();
    }
    arm();
  }

  void showFlash(String t) {
    setState(() => flash = t);
    flashT?.cancel();
    flashT = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => flash = '');
    });
  }

  Future<void> seekBy(int sec) async {
    final p = await c.position ?? Duration.zero;
    var t = p + Duration(seconds: sec);
    final d = c.value.duration;
    if (t < Duration.zero) t = Duration.zero;
    if (t > d) t = d;
    await c.seekTo(t);
    if (mounted) showFlash(sec > 0 ? '+$sec s' : '$sec s');
  }

  void toggleFs() {
    fs = !fs;
    SystemChrome.setPreferredOrientations(fs
        ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
        : [DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(
        fs ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
    setState(() {});
    arm();
  }

  Widget badge(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.black54, borderRadius: BorderRadius.circular(20)),
        child: Text(t,
            style: const TextStyle(color: Colors.white, fontSize: 20)),
      );

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Center(child: CircularProgressIndicator());
    final v = c.value;
    final maxMs =
        v.duration.inMilliseconds > 0 ? v.duration.inMilliseconds.toDouble() : 1.0;
    final cur = v.position.inMilliseconds.toDouble().clamp(0.0, maxMs).toDouble();

    return Container(
      color: Colors.black,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: toggleShow,
        onDoubleTapDown: (d) => tapPos = d.localPosition,
        onDoubleTap: () {
          final w = context.size?.width ?? 0;
          seekBy(tapPos.dx < w / 2 ? -10 : 10);
        },
        onLongPressStart: (_) {
          c.setPlaybackSpeed(2.0);
          setState(() => boost = true);
        },
        onLongPressEnd: (_) {
          c.setPlaybackSpeed(speed);
          setState(() => boost = false);
        },
        child: Stack(children: [
          Center(
              child: AspectRatio(
                  aspectRatio: v.aspectRatio, child: VideoPlayer(c))),
          if (flash.isNotEmpty) Center(child: badge(flash)),
          if (boost)
            Align(
                alignment: Alignment.topCenter,
                child: SafeArea(child: badge('2x'))),
          if (show) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Row(children: [
                  const BackButton(color: Colors.white),
                  const Spacer(),
                  PopupMenuButton<double>(
                    initialValue: speed,
                    onSelected: (s) {
                      speed = s;
                      c.setPlaybackSpeed(s);
                      setState(() {});
                      arm();
                    },
                    itemBuilder: (_) => [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                        .map((s) =>
                            PopupMenuItem<double>(value: s, child: Text('${s}x')))
                        .toList(),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text('${speed}x',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 18)),
                    ),
                  ),
                ]),
              ),
            ),
            Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    iconSize: 44,
                    color: Colors.white,
                    icon: const Icon(Icons.replay_10),
                    onPressed: () => seekBy(-10)),
                const SizedBox(width: 24),
                IconButton(
                    iconSize: 64,
                    color: Colors.white,
                    icon: Icon(v.isPlaying
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled),
                    onPressed: playPause),
                const SizedBox(width: 24),
                IconButton(
                    iconSize: 44,
                    color: Colors.white,
                    icon: const Icon(Icons.forward_10),
                    onPressed: () => seekBy(10)),
              ]),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Row(children: [
                  const SizedBox(width: 12),
                  Text(_fmt(v.position),
                      style: const TextStyle(color: Colors.white)),
                  Expanded(
                    child: Slider(
                      value: cur,
                      max: maxMs,
                      onChanged: (x) {
                        c.seekTo(Duration(milliseconds: x.toInt()));
                        arm();
                      },
                    ),
                  ),
                  Text(_fmt(v.duration),
                      style: const TextStyle(color: Colors.white)),
                  IconButton(
                      color: Colors.white,
                      icon: Icon(
                          fs ? Icons.fullscreen_exit : Icons.fullscreen),
                      onPressed: toggleFs),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
