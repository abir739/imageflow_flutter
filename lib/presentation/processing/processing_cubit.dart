import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/logger.dart';
import '../../domain/entities/processing_status.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/errors/processing_exception.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/notice.dart';
import '../document_editor/document_editor_args.dart';
import '../face_editor/face_editor_args.dart';

part 'processing_state.dart';

/// Runs the processing pipeline once, reports each step, and ends with the
/// editor to open or an error.
class ProcessingCubit extends Cubit<ProcessingState> {
  ProcessingCubit(this._repository) : super(const ProcessingState());

  final ImageProcessingRepository _repository;

  // Debug timing of each pipeline step, logged when the next step starts.
  final _stepClock = Stopwatch();
  final _totalClock = Stopwatch();

  void _step(ProcessingState next) {
    if (_stepClock.isRunning) {
      logDebug('${state.status.name}: ${_stepClock.elapsedMilliseconds} ms');
    }
    if (next.status == ProcessingStatus.completed) {
      logDebug('total: ${_totalClock.elapsedMilliseconds} ms');
    }
    _stepClock
      ..reset()
      ..start();
    emit(next);
  }

  /// [mode] is the tool the user picked, or null to let the analysis decide.
  Future<void> process(String? imagePath, {ProcessingType? mode}) async {
    if (imagePath == null) {
      emit(
        state.copyWith(
          status: ProcessingStatus.error,
          errorMessage: 'No image provided',
        ),
      );
      return;
    }

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    _totalClock
      ..reset()
      ..start();
    try {
      _step(
        state.copyWith(
          status: ProcessingStatus.analyzingImage,
          imagePath: imagePath,
        ),
      );
      final analysis = await _repository.analyze(imagePath);
      if (isClosed) return;
      final type = mode ?? analysis.type;
      if (type == ProcessingType.face && analysis.faces.isEmpty) {
        throw const ProcessingException.noFaces();
      }

      switch (type) {
        case ProcessingType.face:
          final original = await _repository.persistOriginal(imagePath, id);
          if (isClosed) return;
          _step(
            state.copyWith(
              status: ProcessingStatus.completed,
              faceEditor: FaceEditorArgs(
                id: id,
                imagePath: original,
                faces: analysis.faces,
              ),
            ),
          );
        case ProcessingType.document:
          // Finds the page corners; the user checks them in the document
          // editor, which finishes the scan.
          _step(state.copyWith(status: ProcessingStatus.detectingDocument));
          final original = await _repository.persistOriginal(imagePath, id);
          final detection = await _repository.detectDocument(
            original,
            analysis.textBoxes,
          );
          if (isClosed) return;
          _step(
            state.copyWith(
              status: ProcessingStatus.completed,
              documentEditor: DocumentEditorArgs(
                id: id,
                imagePath: original,
                detection: detection,
                extractedText: analysis.text,
              ),
            ),
          );
        case ProcessingType.unknown:
          throw const ProcessingException.nothingDetected();
      }
    } catch (e, stackTrace) {
      logDebug('Processing failed', error: e, stackTrace: stackTrace);
      if (isClosed) return;
      final message = e is ProcessingException
          ? e.userMessage
          : 'Something went wrong. Please try again.';
      emit(
        state.copyWith(
          status: ProcessingStatus.error,
          errorMessage: message,
          notice: Notice('Processing Failed', message),
        ),
      );
    }
  }
}
