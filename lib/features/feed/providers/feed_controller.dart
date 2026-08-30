import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/movie.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

class FeedState {
  final List<Movie> movies;
  final bool isLoading;
  final bool hasReachedMax;
  final int currentIndex;

  FeedState({
    this.movies = const [],
    this.isLoading = false,
    this.hasReachedMax = false,
    this.currentIndex = 0,
  });

  FeedState copyWith({
    List<Movie>? movies,
    bool? isLoading,
    bool? hasReachedMax,
    int? currentIndex,
  }) {
    return FeedState(
      movies: movies ?? this.movies,
      isLoading: isLoading ?? this.isLoading,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      currentIndex: currentIndex ?? this.currentIndex,
    );
  }
}

class FeedController extends StateNotifier<FeedState> {
  final SupabaseClient _supabase;
  static const int _pageSize = 10;

  FeedController(this._supabase) : super(FeedState()) {
    fetchMovies();
  }

  Future<void> fetchMovies() async {
    if (state.isLoading || state.hasReachedMax) return;

    state = state.copyWith(isLoading: true);

    try {
      final response = await _supabase
          .from('movies_feed')
          .select()
          .order('created_at', ascending: false)
          .range(state.movies.length, state.movies.length + _pageSize - 1);

      final List<Movie> newMovies = (response as List<dynamic>)
          .map((item) => Movie.fromJson(item as Map<String, dynamic>))
          .toList();

      state = state.copyWith(
        movies: [...state.movies, ...newMovies],
        isLoading: false,
        hasReachedMax: newMovies.length < _pageSize,
      );
    } catch (e) {
      // Handle error
      state = state.copyWith(isLoading: false);
    }
  }

  void setCurrentIndex(int index) {
    state = state.copyWith(currentIndex: index);

    // Fetch more when nearing the end
    if (index >= state.movies.length - 3) {
      fetchMovies();
    }
  }

  Future<void> toggleLike(String movieId) async {
    try {
      // Optimistic update
      final index = state.movies.indexWhere((m) => m.id == movieId);
      if (index != -1) {
        final movie = state.movies[index];
        final newMovies = List<Movie>.from(state.movies);

        // We increment for demo since we don't track "has_liked" per user in the UI yet.
        // In a real app, this should toggle based on local state.
        newMovies[index] = movie.copyWith(likesCount: movie.likesCount + 1);

        state = state.copyWith(movies: newMovies);

        await _supabase.rpc('toggle_like', params: {'movie_id_param': movieId});
      }
    } catch (e) {
      // For a robust implementation, store previous state and revert here.
    }
  }
}

final feedControllerProvider = StateNotifierProvider<FeedController, FeedState>((ref) {
  return FeedController(ref.read(supabaseClientProvider));
});
