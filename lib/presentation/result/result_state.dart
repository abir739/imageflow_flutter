part of 'result_cubit.dart';

class ResultState extends Equatable {
  const ResultState({
    this.isLoading = true,
    this.item,
    this.errorMessage = '',
    this.showBefore = true,
    this.notice,
  });

  final bool isLoading;

  /// Null while loading, or when it could not be loaded.
  final ProcessedItem? item;
  final String errorMessage;

  /// Which image of a protected photo is shown: the original or the result.
  final bool showBefore;

  /// Latest message to show; each new one is shown once.
  final Notice? notice;

  ResultState copyWith({
    bool? isLoading,
    ProcessedItem? item,
    String? errorMessage,
    bool? showBefore,
    Notice? notice,
  }) => ResultState(
    isLoading: isLoading ?? this.isLoading,
    item: item ?? this.item,
    errorMessage: errorMessage ?? this.errorMessage,
    showBefore: showBefore ?? this.showBefore,
    notice: notice ?? this.notice,
  );

  @override
  List<Object?> get props => [
    isLoading,
    item,
    errorMessage,
    showBefore,
    notice,
  ];
}
