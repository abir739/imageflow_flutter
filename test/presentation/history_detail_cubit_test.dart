import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/presentation/history_detail/history_detail_cubit.dart';
import 'package:open_file/open_file.dart';

import 'fake_history_repository.dart';

class FailingDeleteRepository extends FakeHistoryRepository {
  @override
  Future<void> delete(String id) async => throw Exception('disk error');
}

/// Answers only when the test says so.
class SlowRepository extends FakeHistoryRepository {
  final answer = Completer<ProcessedItem?>();

  @override
  Future<ProcessedItem?> getById(String id) => answer.future;
}

void main() {
  final scan = ProcessedItem(
    id: 'a',
    type: ProcessingType.document,
    createdAt: DateTime(2026, 3, 4),
    originalPath: '/a.jpg',
    outputPath: '/a.pdf',
    thumbnailPath: '/a.thumb.jpg',
  );

  late FakeHistoryRepository history;
  late List<String> opened;

  setUp(() {
    history = FakeHistoryRepository()..items['a'] = scan;
    opened = [];
  });

  HistoryDetailCubit build({ResultType result = ResultType.done}) =>
      HistoryDetailCubit(
        history,
        openFile: (path) async {
          opened.add(path);
          return OpenResult(type: result, message: 'no viewer');
        },
      );

  blocTest<HistoryDetailCubit, HistoryDetailState>(
    'loads the item',
    build: build,
    act: (cubit) => cubit.load('a'),
    expect: () => [HistoryDetailState(isLoading: false, item: scan)],
  );

  for (final (id, reason) in [
    ('missing', 'Item not found'),
    (null, 'No item ID provided'),
  ]) {
    blocTest<HistoryDetailCubit, HistoryDetailState>(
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

  blocTest<HistoryDetailCubit, HistoryDetailState>(
    'delete removes the item and reports it',
    build: build,
    act: (cubit) async {
      await cubit.load('a');
      await cubit.deleteItem();
    },
    verify: (cubit) {
      expect(history.items, isEmpty);
      expect(cubit.state.isDeleted, isTrue);
      expect(cubit.state.notice!.title, 'Deleted');
    },
  );

  blocTest<HistoryDetailCubit, HistoryDetailState>(
    'the same delete error is reported each time',
    setUp: () => history = FailingDeleteRepository()..items['a'] = scan,
    build: build,
    act: (cubit) async {
      await cubit.load('a');
      await cubit.deleteItem();
      await cubit.deleteItem();
    },
    skip: 1, // the loaded item
    expect: () => [
      for (var i = 0; i < 2; i++)
        isA<HistoryDetailState>()
            .having((s) => s.isDeleted, 'isDeleted', isFalse)
            .having((s) => s.notice!.message, 'message', contains('disk')),
    ],
  );

  blocTest<HistoryDetailCubit, HistoryDetailState>(
    'opening a PDF says nothing when it works',
    build: build,
    act: (cubit) async {
      await cubit.load('a');
      await cubit.openPdf();
    },
    skip: 1,
    expect: () => <HistoryDetailState>[],
    verify: (_) => expect(opened, ['/a.pdf']),
  );

  blocTest<HistoryDetailCubit, HistoryDetailState>(
    'opening a PDF without a viewer says why',
    build: () => build(result: ResultType.noAppToOpen),
    act: (cubit) async {
      await cubit.load('a');
      await cubit.openPdf();
    },
    verify: (cubit) =>
        expect(cubit.state.notice!.message, 'Failed to open PDF: no viewer'),
  );

  test('leaving while the item loads is safe', () async {
    final slow = SlowRepository();
    final cubit = HistoryDetailCubit(slow);
    final loading = cubit.load('a');
    await cubit.close();
    slow.answer.complete(scan);
    await loading; // would throw if the cubit emitted after closing
  });
}
