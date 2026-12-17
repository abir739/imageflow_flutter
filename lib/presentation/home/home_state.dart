part of 'home_cubit.dart';

class HomeState extends Equatable {
  const HomeState({this.items = const [], this.filter, this.notice});

  /// The whole history, newest first.
  final List<ProcessedItem> items;

  /// History filter; null shows everything.
  final ProcessingType? filter;

  /// Latest message to show; each new one is shown once.
  final Notice? notice;

  List<ProcessedItem> get visibleItems => filter == null
      ? items
      : items.where((item) => item.type == filter).toList();

  int countOf(ProcessingType type) =>
      items.where((item) => item.type == type).length;

  @override
  List<Object?> get props => [items, filter, notice];
}
