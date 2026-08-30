import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import '../models/movie.dart';

class VideoPlayerItem extends StatefulWidget {
  final Movie movie;
  final bool isPlaying;
  final VoidCallback? onLike;

  const VideoPlayerItem({
    super.key,
    required this.movie,
    required this.isPlaying,
    this.onLike,
  });

  @override
  State<VideoPlayerItem> createState() => _VideoPlayerItemState();
}

class _VideoPlayerItemState extends State<VideoPlayerItem> with SingleTickerProviderStateMixin {
  VideoPlayerController? _controller;
  bool _isInitialized = false;

  bool _showHeart = false;
  Offset? _tapPosition;
  late AnimationController _heartController;
  late Animation<double> _heartScale;
  Timer? _heartTimer;

  @override
  void initState() {
    super.initState();
    _heartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _heartScale = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(
      parent: _heartController,
      curve: Curves.elasticOut,
    ));

    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      final fileInfo = await DefaultCacheManager().getFileFromCache(widget.movie.videoUrl);
      if (fileInfo != null) {
        _controller = VideoPlayerController.file(fileInfo.file);
      } else {
        _controller = VideoPlayerController.networkUrl(Uri.parse(widget.movie.videoUrl));
        // Start caching in the background
        DefaultCacheManager().downloadFile(widget.movie.videoUrl);
      }

      await _controller!.initialize();
      if (!mounted) {
        _controller!.dispose();
        return;
      }

      _controller!.setLooping(true);
      setState(() {
        _isInitialized = true;
      });
      if (widget.isPlaying) {
        _controller!.play();
      }
    } catch (e) {
      debugPrint('Video initialization error: $e');
    }
  }

  @override
  void didUpdateWidget(VideoPlayerItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _controller?.play();
      } else {
        _controller?.pause();
      }
    }
  }

  void _handleDoubleTap(TapDownDetails details) {
    setState(() {
      _tapPosition = details.localPosition;
      _showHeart = true;
    });

    _heartController.forward(from: 0.0);

    if (widget.onLike != null) {
      widget.onLike!();
    }

    _heartTimer?.cancel();
    _heartTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() {
          _showHeart = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    _heartController.dispose();
    _controller?.pause();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Background Thumbnail / Video
        if (_isInitialized)
          GestureDetector(
            onDoubleTapDown: _handleDoubleTap,
            onTap: () {
              if (_controller!.value.isPlaying) {
                _controller!.pause();
              } else {
                _controller!.play();
              }
              setState(() {});
            },
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _controller!.value.size.width,
                height: _controller!.value.size.height,
                child: VideoPlayer(_controller!),
              ),
            ),
          )
        else if (widget.movie.thumbnailUrl != null)
          CachedNetworkImage(
            imageUrl: widget.movie.thumbnailUrl!,
            fit: BoxFit.cover,
            placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
            errorWidget: (context, url, error) => const Center(child: Icon(Icons.error)),
          )
        else
          const Center(child: CircularProgressIndicator()),

        // Play/Pause overlay icon
        if (_isInitialized && !_controller!.value.isPlaying)
          const Center(
            child: Icon(
              Icons.play_arrow,
              size: 80,
              color: Colors.white54,
            ),
          ),

        // Heart Animation Overlay
        if (_showHeart && _tapPosition != null)
          Positioned(
            left: _tapPosition!.dx - 50,
            top: _tapPosition!.dy - 50,
            child: AnimatedBuilder(
              animation: _heartController,
              builder: (context, child) {
                return Transform.scale(
                  scale: _heartScale.value,
                  child: const Icon(
                    Icons.favorite,
                    color: Colors.red,
                    size: 100,
                  ),
                );
              },
            ),
          ),

        // Gradient Overlay
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.6),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.7, 1.0],
              ),
            ),
          ),
        ),

        // UI Overlay
        Positioned(
          bottom: 20,
          left: 16,
          right: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Left Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.movie.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.movie.description != null)
                      Text(
                        widget.movie.description!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),

              // Right Action Bar
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildActionButton(Icons.favorite, widget.movie.likesCount.toString()),
                  const SizedBox(height: 16),
                  _buildActionButton(Icons.bookmark, 'Save'),
                  const SizedBox(height: 16),
                  _buildActionButton(Icons.share, 'Share'),
                ],
              ),
            ],
          ),
        ),

        // Scrubber
        if (_isInitialized)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: VideoProgressIndicator(
              _controller!,
              allowScrubbing: true,
              padding: EdgeInsets.zero,
              colors: const VideoProgressColors(
                playedColor: Colors.white,
                backgroundColor: Colors.white30,
                bufferedColor: Colors.white54,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActionButton(IconData icon, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 32),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ],
    );
  }
}
