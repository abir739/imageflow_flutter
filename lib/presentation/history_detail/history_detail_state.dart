part of 'history_detail_cubit.dart';

class HistoryDetailState extends Equatable {
  const HistoryDetailState({
    this.isLoading = true,
    this.item,
    this.errorMessage = '',
    this.isDeleted = false,
    this.notice,
  });

  final bool isLoading;

  /// Null while loading, or when it could not be loaded.
  final ProcessedItem? item;
  final String errorMessage;

  /// True once the item is gone: the page closes.
  final bool isDeleted;

  /// Latest message to show; each new one is shown once.
  final Notice? notice;

  HistoryDetailState copyWith({
    bool? isLoading,
    ProcessedItem? item,
    String? errorMessage,
    bool? isDeleted,
    Notice? notice,
  }) => HistoryDetailState(
    isLoading: isLoading ?? this.isLoading,
    item: item ?? this.item,
    errorMessage: errorMessage ?? this.errorMessage,
    isDeleted: isDeleted ?? this.isDeleted,
    notice: notice ?? this.notice,
  );

  @override
  List<Object?> get props => [isLoading, item, errorMessage, isDeleted, notice];
}
