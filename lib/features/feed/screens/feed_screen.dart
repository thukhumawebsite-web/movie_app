import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:preload_page_view/preload_page_view.dart';
import '../providers/feed_controller.dart';
import '../widgets/video_player_item.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> with WidgetsBindingObserver {
  late PreloadPageController _pageController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PreloadPageController();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  bool _isAppActive = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _isAppActive = state == AppLifecycleState.resumed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final feedState = ref.watch(feedControllerProvider);
    final feedNotifier = ref.read(feedControllerProvider.notifier);

    if (feedState.movies.isEmpty && feedState.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (feedState.movies.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No videos available')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: PreloadPageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        preloadPagesCount: 1, // Preload current + 1 next + 1 prev = 3 active controllers
        itemCount: feedState.movies.length + (feedState.hasReachedMax ? 0 : 1),
        onPageChanged: (index) {
          feedNotifier.setCurrentIndex(index);
        },
        itemBuilder: (context, index) {
          if (index == feedState.movies.length) {
            return const Center(child: CircularProgressIndicator());
          }

          final movie = feedState.movies[index];
          final isPlaying = index == feedState.currentIndex && _isAppActive;

          return VideoPlayerItem(
            movie: movie,
            isPlaying: isPlaying,
            onLike: () {
              feedNotifier.toggleLike(movie.id);
            },
          );
        },
      ),
    );
  }
}
