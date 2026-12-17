import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/logger.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/repositories/history_repository.dart';
import '../common/notice.dart';
import '../common/photo_picker.dart';

part 'home_state.dart';

/// Shows the history and picks the photo that starts a capture.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._repository, this._picker) : super(const HomeState());

  final HistoryRepository _repository;
  final PhotoPicker _picker;

  StreamSubscription<void>? _changes;

  /// Loads the history and follows it: any screen that saves or deletes
  /// refreshes the list.
  Future<void> start() {
    _changes ??= _repository.watch().listen((_) => _loadHistory());
    return _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final items = await _repository.getAll();
      if (isClosed) return;
      emit(HomeState(items: items, filter: state.filter, notice: state.notice));
    } catch (e, st) {
      logDebug('Loading history failed', error: e, stackTrace: st);
      _report('Could not load your history.');
    }
  }

  void setFilter(ProcessingType? type) =>
      emit(HomeState(items: state.items, filter: type, notice: state.notice));

  /// Path of the chosen photo, or null if the user cancelled or it failed.
  Future<String?> pickPhoto(ImageSource source) async {
    try {
      return await _picker.pick(source);
    } catch (e, st) {
      logDebug('Picking a photo failed', error: e, stackTrace: st);
      _report('Could not open the camera or gallery.');
      return null;
    }
  }

  Future<void> deleteItem(String id) async {
    try {
      await _repository.delete(id);
    } catch (e, st) {
      logDebug('Deleting failed', error: e, stackTrace: st);
      _report('Could not delete this item.');
    }
  }

  void _report(String message) {
    if (isClosed) return;
    emit(
      HomeState(
        items: state.items,
        filter: state.filter,
        notice: Notice('Error', message),
      ),
    );
  }

  @override
  Future<void> close() {
    _changes?.cancel();
    return super.close();
  }
}
