import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:just_audio_background/just_audio_background.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:photo_manager/photo_manager.dart';

class GlobalAudio {
  static final ja.AudioPlayer player = ja.AudioPlayer();
  static final ValueNotifier<AssetEntity?> currentSong = ValueNotifier<AssetEntity?>(null);
  static String? wallPath;

  static List<AssetEntity> _queue = [];
  static int _index = 0;
  static bool _listenerInitialized = false;

  static void initListener() {
    if (_listenerInitialized) return;
    _listenerInitialized = true;

    player.playerStateStream.listen((state) {
      if (state.processingState == ja.ProcessingState.completed) {
        next();
      }
    });
  }

  static Future<void> playList(List<AssetEntity> items, int startIndex) async {
    if (items.isEmpty) return;
    _queue = List<AssetEntity>.from(items);
    _index = startIndex.clamp(0, _queue.length - 1);
    await _playAtIndex(_index);
  }

  static Future<void> _playAtIndex(int idx) async {
    if (_queue.isEmpty) return;
    _index = idx.clamp(0, _queue.length - 1);
    final song = _queue[_index];
    currentSong.value = song;

    final file = await song.file ?? await song.originFile;
    if (file == null) return;

    final uri = Uri.file(file.path);
    final mediaItem = MediaItem(
      id: song.id,
      title: song.title ?? 'Unknown Track',
      artist: 'PLAYit Pro',
      artUri: (wallPath != null && File(wallPath!).existsSync())
          ? Uri.file(wallPath!)
          : null,
    );

    try {
      await player.setAudioSource(
        ja.AudioSource.uri(uri, tag: mediaItem),
      );
      await player.play();
    } catch (_) {}
  }

  static Future<void> next() async {
    if (_queue.isEmpty) return;
    final nextIdx = (_index + 1) % _queue.length;
    await _playAtIndex(nextIdx);
  }

  static Future<void> previous() async {
    if (_queue.isEmpty) return;
    final prevIdx = (_index - 1 + _queue.length) % _queue.length;
    await _playAtIndex(prevIdx);
  }

  static Future<void> stopAndClose() async {
    try {
      await player.stop();
    } catch (_) {}
    currentSong.value = null;
  }
}

class SwipeVideoPlayer extends StatefulWidget {
  final List<AssetEntity> videos;
  final int initialIndex;
  final Color accent;
  final Set<String> favIds;
  final Function(String) onToggleFav;

  const SwipeVideoPlayer({
    super.key,
    required this.videos,
    required this.initialIndex,
    required this.accent,
    required this.favIds,
    required this.onToggleFav,
  });

  @override
  State<SwipeVideoPlayer> createState() => _SwipeVideoPlayerState();
}

class _SwipeVideoPlayerState extends State<SwipeVideoPlayer> {
  late final PageController _pageCtrl;
  late final Player _player;
  late final VideoController _controller;
  late int _currentIdx;
  bool _loading = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _currentIdx = widget.initialIndex.clamp(0, widget.videos.length - 1);
    _pageCtrl = PageController(initialPage: _currentIdx);
    _player = Player();
    _controller = VideoController(_player);
    _openVideo(_currentIdx);
  }

  Future<void> _openVideo(int idx) async {
    if (widget.videos.isEmpty) return;
    setState(() {
      _currentIdx = idx.clamp(0, widget.videos.length - 1);
      _loading = true;
      _errorText = null;
    });

    final asset = widget.videos[_currentIdx];
    final file = await asset.file ?? await asset.originFile;
    if (!mounted) return;

    if (file == null || !file.existsSync()) {
      setState(() {
        _loading = false;
        _errorText = 'Unable to access video file';
      });
      return;
    }

    try {
      await _player.open(Media(file.path));
      await _player.play();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = 'Playback failed: $e';
      });
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _player.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final currentAsset = widget.videos[_currentIdx];
    final isFav = widget.favIds.contains(currentAsset.id);

    return Scaffold(
      backgroundColor: Colors.black,
      body: PageView.builder(
        controller: _pageCtrl,
        scrollDirection: Axis.vertical,
        itemCount: widget.videos.length,
        onPageChanged: _openVideo,
        itemBuilder: (_, idx) {
          final item = widget.videos[idx];
          return Stack(
            fit: StackFit.expand,
            children: [
              if (idx == _currentIdx)
                _errorText != null
                    ? Center(
                        child: Text(
                          _errorText!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      )
                    : Video(controller: _controller)
              else
                Center(
                  child: Text(
                    item.title ?? 'Video',
                    style: const TextStyle(color: Colors.white54),
                  ),
                ),
              if (idx == _currentIdx && _loading)
                Center(child: CircularProgressIndicator(color: widget.accent)),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                          Expanded(
                            child: Text(
                              item.title ?? 'Video',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              isFav ? Icons.star : Icons.star_border,
                              color: widget.accent,
                            ),
                            onPressed: () {
                              widget.onToggleFav(currentAsset.id);
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                      if (idx == _currentIdx)
                        StreamBuilder<bool>(
                          stream: _player.stream.playing,
                          builder: (_, playSnap) {
                            final playing = playSnap.data ?? false;
                            return StreamBuilder<Duration>(
                              stream: _player.stream.position,
                              builder: (_, posSnap) {
                                final pos = posSnap.data ?? Duration.zero;
                                return StreamBuilder<Duration>(
                                  stream: _player.stream.duration,
                                  builder: (_, durSnap) {
                                    final dur = durSnap.data ?? Duration.zero;
                                    final maxMs = max(dur.inMilliseconds, 1).toDouble();
                                    final curMs = pos.inMilliseconds
                                        .clamp(0, maxMs.toInt())
                                        .toDouble();
                                    return Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Slider(
                                            activeColor: widget.accent,
                                            inactiveColor: Colors.white24,
                                            min: 0,
                                            max: maxMs,
                                            value: curMs,
                                            onChanged: (v) => _player.seek(
                                              Duration(milliseconds: v.toInt()),
                                            ),
                                          ),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                _fmt(pos),
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              IconButton(
                                                icon: Icon(
                                                  playing
                                                      ? Icons.pause_circle_filled
                                                      : Icons.play_circle_filled,
                                                  color: widget.accent,
                                                  size: 42,
                                                ),
                                                onPressed: () => playing
                                                    ? _player.pause()
                                                    : _player.play(),
                                              ),
                                              Text(
                                                _fmt(dur),
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class VinylAudioPlayer extends StatefulWidget {
  final Color accent;
  final String? wall;
  final double opacity;
  final double blur;
  final Set<String> favIds;
  final Map<String, String> songArts;
  final Function(String) onToggleFav;

  const VinylAudioPlayer({
    super.key,
    required this.accent,
    required this.wall,
    required this.opacity,
    required this.blur,
    required this.favIds,
    required this.songArts,
    required this.onToggleFav,
  });

  @override
  State<VinylAudioPlayer> createState() => _VinylAudioPlayerState();
}

class _VinylAudioPlayerState extends State<VinylAudioPlayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinCtrl;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    if (GlobalAudio.player.playing) {
      _spinCtrl.repeat();
    }
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AssetEntity?>(
      valueListenable: GlobalAudio.currentSong,
      builder: (_, song, __) {
        final title = song?.title ?? 'No Song Selected';
        final artPath = song != null ? widget.songArts[song.id] : null;
        final isFav = song != null && widget.favIds.contains(song.id);

        return Stack(
          fit: StackFit.expand,
          children: [
            if (widget.wall != null)
              Image.file(File(widget.wall!), fit: BoxFit.cover)
            else
              Container(color: const Color(0xFF0E120C)),
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: widget.blur, sigmaY: widget.blur),
              child: Container(
                color: Colors.black.withValues(
                  alpha: widget.wall != null ? widget.opacity : 0.45,
                ),
              ),
            ),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 30),
                  onPressed: () => Navigator.pop(context),
                ),
                title: const Text('Now Playing', style: TextStyle(fontSize: 16)),
                centerTitle: true,
                actions: [
                  if (song != null)
                    IconButton(
                      icon: Icon(
                        isFav ? Icons.star : Icons.star_border,
                        color: widget.accent,
                      ),
                      onPressed: () {
                        widget.onToggleFav(song.id);
                        setState(() {});
                      },
                    ),
                ],
              ),
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    StreamBuilder<ja.PlayerState>(
                      stream: GlobalAudio.player.playerStateStream,
                      builder: (_, snap) {
                        final playing = snap.data?.playing ?? false;
                        if (playing && !_spinCtrl.isAnimating) {
                          _spinCtrl.repeat();
                        } else if (!playing && _spinCtrl.isAnimating) {
                          _spinCtrl.stop();
                        }
                        return RotationTransition(
                          turns: _spinCtrl,
                          child: Container(
                            width: 230,
                            height: 230,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black87,
                              border: Border.all(color: widget.accent, width: 4),
                              image: (artPath != null && File(artPath).existsSync())
                                  ? DecorationImage(
                                      image: FileImage(File(artPath)),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: (artPath == null || !File(artPath).existsSync())
                                ? Icon(Icons.album, size: 110, color: widget.accent)
                                : null,
                          ),
                        );
                      },
                    ),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    StreamBuilder<Duration>(
                      stream: GlobalAudio.player.positionStream,
                      builder: (_, posSnap) {
                        final pos = posSnap.data ?? Duration.zero;
                        final dur = GlobalAudio.player.duration ?? Duration.zero;
                        final maxMs = max(dur.inMilliseconds, 1).toDouble();
                        final curMs = pos.inMilliseconds
                            .clamp(0, maxMs.toInt())
                            .toDouble();
                        return Column(
                          children: [
                            Slider(
                              activeColor: widget.accent,
                              inactiveColor: Colors.white24,
                              min: 0,
                              max: maxMs,
                              value: curMs,
                              onChanged: (v) => GlobalAudio.player.seek(
                                Duration(milliseconds: v.toInt()),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _fmt(pos),
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                                Text(
                                  _fmt(dur),
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.skip_previous, color: Colors.white, size: 36),
                          onPressed: GlobalAudio.previous,
                        ),
                        const SizedBox(width: 18),
                        StreamBuilder<ja.PlayerState>(
                          stream: GlobalAudio.player.playerStateStream,
                          builder: (_, snap) {
                            final playing = snap.data?.playing ?? false;
                            return IconButton(
                              icon: Icon(
                                playing
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_filled,
                                color: widget.accent,
                                size: 68,
                              ),
                              onPressed: () => playing
                                  ? GlobalAudio.player.pause()
                                  : GlobalAudio.player.play(),
                            );
                          },
                        ),
                        const SizedBox(width: 18),
                        IconButton(
                          icon: const Icon(Icons.skip_next, color: Colors.white, size: 36),
                          onPressed: GlobalAudio.next,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

