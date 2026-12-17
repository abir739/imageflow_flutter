import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:open_file/open_file.dart';

import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../common/notice.dart';

part 'history_detail_state.dart';

/// Loads one history item, opens its PDF and deletes it.
class HistoryDetailCubit extends Cubit<HistoryDetailState> {
  HistoryDetailCubit(
    this._repository, {
    Future<OpenResult> Function(String path) openFile = OpenFile.open,
  }) : _openFile = openFile,
       super(const HistoryDetailState());

  final HistoryRepository _repository;
  final Future<OpenResult> Function(String path) _openFile;

  Future<void> load(String? itemId) async {
    try {
      if (itemId == null) throw Exception('No item ID provided');
      final item = await _repository.getById(itemId);
      if (isClosed) return;
      if (item == null) throw Exception('Item not found');
      emit(state.copyWith(isLoading: false, item: item));
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: e.toString(),
          notice: Notice('Error', 'Failed to load item: $e'),
        ),
      );
    }
  }

  /// Opens the PDF in the phone's viewer.
  Future<void> openPdf() async {
    final item = state.item;
    if (item == null) return;
    String? problem;
    try {
      final result = await _openFile(item.outputPath);
      if (result.type != ResultType.done) problem = result.message;
    } catch (e) {
      problem = '$e';
    }
    if (isClosed || problem == null) return;
    emit(
      state.copyWith(notice: Notice('Error', 'Failed to open PDF: $problem')),
    );
  }

  Future<void> deleteItem() async {
    final item = state.item;
    if (item == null) return;
    try {
      await _repository.delete(item.id);
      if (isClosed) return;
      emit(
        state.copyWith(
          isDeleted: true,
          notice: Notice('Deleted', 'Item removed from history'),
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(notice: Notice('Error', 'Failed to delete: $e')));
    }
  }
}
