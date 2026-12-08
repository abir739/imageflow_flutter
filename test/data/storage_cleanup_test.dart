import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/data/storage/storage_cleanup.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late Directory originals;
  late Directory temp;
  final past = DateTime(2026, 1, 1);

  File make(Directory dir, String name, {DateTime? modified}) {
    final f = File(p.join(dir.path, name))..writeAsStringSync('x');
    f.setLastModifiedSync(modified ?? past);
    return f;
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('imageflow_cleanup');
    originals = Directory(p.join(root.path, 'originals'))..createSync();
    temp = Directory(p.join(root.path, 'tmp'))..createSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<int> run(Set<String> keep) => deleteUnusedFiles(
    directories: [originals, temp, Directory(p.join(root.path, 'missing'))],
    keepNames: keep,
    olderThan: DateTime(2026, 6, 1),
    tempPrefixes: {
      temp.path: ['scan_'],
    },
  );

  test('deletes files no history item uses, keeps the rest', () async {
    final kept = make(originals, 'original_1.jpg');
    final orphan = make(originals, 'original_2.jpg');

    expect(await run({'original_1.jpg'}), 1);
    expect(kept.existsSync(), isTrue);
    expect(orphan.existsSync(), isFalse);
  });

  test('keeps files newer than the cutoff (a scan in progress)', () async {
    final fresh = make(
      originals,
      'original_3.jpg',
      modified: DateTime(2026, 7, 1),
    );
    expect(await run({}), 0);
    expect(fresh.existsSync(), isTrue);
  });

  test('in the shared temp folder, only touches our own prefixes', () async {
    final ours = make(temp, 'scan_1_magicColor_9.jpg');
    final plugin = make(temp, 'image_picker_123.jpg');

    expect(await run({}), 1);
    expect(ours.existsSync(), isFalse);
    expect(plugin.existsSync(), isTrue);
  });

  test('matches by file name, so stale absolute paths still count', () async {
    final kept = make(originals, 'original_4.jpg');
    // History stored a path from an older app container.
    final keep = {p.basename('/old/container/originals/original_4.jpg')};
    expect(await run(keep), 0);
    expect(kept.existsSync(), isTrue);
  });
}
