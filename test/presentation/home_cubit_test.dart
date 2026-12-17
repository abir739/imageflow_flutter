import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/presentation/home/home_cubit.dart';
import 'package:image_picker/image_picker.dart';

import 'fake_history_repository.dart';
import 'fake_photo_picker.dart';

class BrokenRepository extends FakeHistoryRepository {
  @override
  Future<List<ProcessedItem>> getAll() async => throw Exception('corrupt');

  @override
  Future<void> delete(String id) async => throw Exception('disk error');
}

/// Answers only when the test says so.
class SlowRepository extends FakeHistoryRepository {
  final answer = Completer<List<ProcessedItem>>();

  @override
  Future<List<ProcessedItem>> getAll() => answer.future;
}

class BrokenPicker extends FakePhotoPicker {
  @override
  Future<String?> pick(ImageSource source) async => throw Exception('denied');
}

void main() {
  ProcessedItem item(String id, ProcessingType type, int day) => ProcessedItem(
    id: id,
    type: type,
    createdAt: DateTime(2026, 1, day),
    originalPath: '/$id.jpg',
    outputPath: '/$id.out',
    thumbnailPath: '/$id.thumb.jpg',
  );

  final scan = item('a', ProcessingType.document, 1);
  final faces = item('b', ProcessingType.face, 2);

  late FakeHistoryRepository history;
  late FakePhotoPicker picker;

  setUp(() {
    history = FakeHistoryRepository()
      ..items['a'] = scan
      ..items['b'] = faces;
    picker = FakePhotoPicker();
  });

  HomeCubit build() => HomeCubit(history, picker);

  blocTest<HomeCubit, HomeState>(
    'loads the history, newest first',
    build: build,
    act: (cubit) => cubit.start(),
    expect: () => [
      HomeState(items: [faces, scan]),
    ],
  );

  test('the filter changes what is visible, not the counts', () async {
    final cubit = build();
    addTearDown(cubit.close);
    await cubit.start();

    cubit.setFilter(ProcessingType.face);
    expect(cubit.state.visibleItems, [faces]);
    expect(cubit.state.items, hasLength(2));
    expect(cubit.state.countOf(ProcessingType.document), 1);

    cubit.setFilter(null);
    expect(cubit.state.visibleItems, [faces, scan]);
  });

  blocTest<HomeCubit, HomeState>(
    'saves and deletes from any screen reload the list, keeping the filter',
    build: build,
    act: (cubit) async {
      await cubit.start();
      cubit.setFilter(ProcessingType.document);
      await history.save(item('c', ProcessingType.document, 3));
      await pumpEventQueue();
      await history.delete('a');
      await pumpEventQueue();
    },
    verify: (cubit) {
      expect(cubit.state.filter, ProcessingType.document);
      expect(cubit.state.visibleItems.map((i) => i.id), ['c']);
      expect(cubit.state.items.map((i) => i.id), ['c', 'b']);
    },
  );

  blocTest<HomeCubit, HomeState>(
    'errors are reported, also when the same one repeats',
    setUp: () => history = BrokenRepository(),
    build: build,
    act: (cubit) async {
      await cubit.start();
      await cubit.deleteItem('a');
      await cubit.deleteItem('a');
    },
    expect: () => [
      for (final message in [
        'Could not load your history.',
        'Could not delete this item.',
        'Could not delete this item.',
      ])
        isA<HomeState>().having((s) => s.notice!.message, 'message', message),
    ],
  );

  test('picking returns the photo, or null when cancelled', () async {
    final cubit = build();
    addTearDown(cubit.close);
    expect(await cubit.pickPhoto(ImageSource.camera), isNull);
    picker.next = '/photo.jpg';
    expect(await cubit.pickPhoto(ImageSource.gallery), '/photo.jpg');
    expect(picker.requests, [ImageSource.camera, ImageSource.gallery]);
    expect(cubit.state.notice, isNull);
  });

  test('a picker that fails is reported, and gives no photo', () async {
    final cubit = HomeCubit(history, BrokenPicker());
    addTearDown(cubit.close);
    expect(await cubit.pickPhoto(ImageSource.camera), isNull);
    expect(
      cubit.state.notice!.message,
      'Could not open the camera or gallery.',
    );
  });

  test('closing stops listening, also during a slow load', () async {
    final slow = SlowRepository();
    final cubit = HomeCubit(slow, picker);
    final loading = cubit.start();
    await cubit.close();
    slow.answer.complete([scan]);
    await loading; // would throw if the cubit emitted after closing
    await slow.save(scan);
    await pumpEventQueue();
    expect(cubit.state.items, isEmpty);
  });
}
