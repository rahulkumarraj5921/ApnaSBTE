import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_preferences_provider.dart';
import '../data/notice_repository.dart';
import '../models/notice_model.dart';

/// Immutable UI state for the Notice Board feed, filters, and search.
@immutable
class NoticeFeedState {
  const NoticeFeedState({
    required this.items,
    required this.source,
    this.selectedCategory = 'All',
    this.searchQuery = '',
  });

  final List<NoticeItem> items;
  final NoticeFeedSource source;
  final String selectedCategory;
  final String searchQuery;

  bool get isLive => source.isLive;

  NoticeItem? get latestNotice => items.isEmpty ? null : items.first;

  List<NoticeItem> get filteredItems {
    final normalized = searchQuery.trim().toLowerCase();
    return items.where((item) {
      if (selectedCategory != 'All' &&
          item.category.toLowerCase() != selectedCategory.toLowerCase()) {
        return false;
      }
      if (normalized.isEmpty) return true;
      return item.title.toLowerCase().contains(normalized) ||
          item.summary.toLowerCase().contains(normalized) ||
          item.category.toLowerCase().contains(normalized);
    }).toList(growable: false);
  }

  NoticeFeedState copyWith({
    List<NoticeItem>? items,
    NoticeFeedSource? source,
    String? selectedCategory,
    String? searchQuery,
  }) {
    return NoticeFeedState(
      items: items ?? this.items,
      source: source ?? this.source,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

/// Shared [NoticeRepository] provider.
final noticeRepositoryProvider = Provider<NoticeRepository>((ref) {
  return NoticeRepository(ref.watch(sharedPreferencesProvider));
});

/// Async notifier managing notice fetching, pull-to-refresh, category filters, and search.
class NoticeNotifier extends AsyncNotifier<NoticeFeedState> {
  @override
  Future<NoticeFeedState> build() async {
    final result = await ref.watch(noticeRepositoryProvider).fetchNotices();
    return NoticeFeedState(
      items: result.items,
      source: result.source,
    );
  }

  /// Refreshes notices from Firestore or live official feed while preserving filters.
  Future<void> refresh() async {
    final previous = state.value;
    final result = await ref.read(noticeRepositoryProvider).fetchNotices();
    state = AsyncData<NoticeFeedState>(
      NoticeFeedState(
        items: result.items,
        source: result.source,
        selectedCategory: previous?.selectedCategory ?? 'All',
        searchQuery: previous?.searchQuery ?? '',
      ),
    );
  }

  void setCategory(String category) {
    final current = state.value;
    if (current == null || current.selectedCategory == category) return;
    state = AsyncData<NoticeFeedState>(
      current.copyWith(selectedCategory: category),
    );
  }

  void setSearchQuery(String query) {
    final current = state.value;
    if (current == null || current.searchQuery == query) return;
    state = AsyncData<NoticeFeedState>(
      current.copyWith(searchQuery: query),
    );
  }

  void clearFilters() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData<NoticeFeedState>(
      current.copyWith(selectedCategory: 'All', searchQuery: ''),
    );
  }
}

/// Global Riverpod provider exposing the Notice Board feed state.
final noticeProvider =
    AsyncNotifierProvider<NoticeNotifier, NoticeFeedState>(NoticeNotifier.new);

/// Convenience provider returning the most recent notice for the Home banner.
final latestNoticeProvider = Provider<NoticeItem?>((ref) {
  return ref.watch(noticeProvider).value?.latestNotice;
});
