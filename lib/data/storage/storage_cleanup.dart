import 'dart:io';

import 'package:path/path.dart' as p;

/// Deletes files in [directories] that no history item uses: leftovers of
/// scans that were never saved because the app was closed mid-way.
///
/// Files are matched by name, not full path, because iOS moves the app
/// container on updates and stored absolute paths can go stale. Only files
/// last modified before [olderThan] are touched, so a scan running right now
/// is safe. In directories listed in [tempPrefixes] only files whose name
/// starts with one of the prefixes are considered.
///
/// Returns how many files were deleted.
Future<int> deleteUnusedFiles({
  required List<Directory> directories,
  required Set<String> keepNames,
  required DateTime olderThan,
  Map<String, List<String>> tempPrefixes = const {},
}) async {
  var deleted = 0;
  for (final dir in directories) {
    if (!await dir.exists()) continue;
    final prefixes = tempPrefixes[dir.path];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (keepNames.contains(name)) continue;
      if (prefixes != null && !prefixes.any(name.startsWith)) continue;
      try {
        if ((await entity.lastModified()).isAfter(olderThan)) continue;
        await entity.delete();
        deleted++;
      } on FileSystemException {
        // Gone or locked: try again next start.
      }
    }
  }
  return deleted;
}
