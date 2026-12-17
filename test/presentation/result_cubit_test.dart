import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/presentation/result/result_cubit.dart';
import 'package:open_file/open_file.dart';

import 'fake_history_repository.dart';

/// Answers only when the test says so.
class SlowRepository extends FakeHistoryRepository {
  final answer = Completer<ProcessedItem?>();

  @override
  Future<ProcessedItem?> getById(String id) => answer.future;
}

void main() {
  final item = ProcessedItem(
    id: 'a',
    type: ProcessingType.document,
    createdAt: DateTime(2026, 3, 4),
    originalPath: '/a.jpg',
    outputPath: '/a.pdf',
    thumbnailPath: '/a.thumb.jpg',
  );

  ResultCubit build({ResultType result = ResultType.done}) => ResultCubit(
    FakeHistoryRepository()..items['a'] = item,
    openFile: (path) async => OpenResult(type: result, message: path),
  );

  blocTest<ResultCubit, ResultState>(
    'loads the item, showing the original first',
    build: build,
    act: (cubit) => cubit.load('a'),
    expect: () => [ResultState(isLoading: false, item: item)],
    verify: (cubit) => expect(cubit.state.showBefore, isTrue),
  );

  for (final (id, reason) in [
    ('missing', 'Item not found'),
    (null, 'No item ID provided'),
  ]) {
    blocTest<ResultCubit, ResultState>(
      'id $id ends in an error, not in endless loading',
      build: build,
      act: (cubit) => cubit.load(id),
      verify: (cubit) {
        expect(cubit.state.isLoading, isFalse);
        expect(cubit.state.item, isNull);
        expect(cubit.state.errorMessage, contains(reason));
        expect(cubit.state.notice!.message, contains(reason));
      },
    );
  }

  blocTest<ResultCubit, ResultState>(
    'before and after: choosing the shown one again changes nothing',
    build: build,
    act: (cubit) async {
      await cubit.load('a');
      cubit
        ..show(before: true)
        ..show(before: false)
        ..show(before: false)
        ..show(before: true);
    },
    expect: () => [
      ResultState(isLoading: false, item: item),
      ResultState(isLoading: false, item: item, showBefore: false),
      ResultState(isLoading: false, item: item),
    ],
  );

  blocTest<ResultCubit, ResultState>(
    'a PDF that cannot be opened says why, each time',
    build: () => build(result: ResultType.error),
    act: (cubit) async {
      await cubit.load('a');
      await cubit.openPdf();
      await cubit.openPdf();
    },
    skip: 1, // the loaded item
    expect: () => [
      for (var i = 0; i < 2; i++)
        isA<ResultState>().having(
          (s) => s.notice!.message,
          'message',
          'Failed to open PDF: /a.pdf',
        ),
    ],
  );

  test('leaving while the result loads is safe', () async {
    final slow = SlowRepository();
    final cubit = ResultCubit(slow);
    final loading = cubit.load('a');
    await cubit.close();
    slow.answer.complete(item);
    await loading; // would throw if the cubit emitted after closing
  });
}
