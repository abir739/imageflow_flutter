import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/data/models/processed_item_model.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';

void main() {
  test('round-trips through the Hive map format', () {
    final item = ProcessedItem(
      id: '42',
      type: ProcessingType.document,
      createdAt: DateTime.utc(2026, 12, 8, 10, 30),
      originalPath: '/a/original.jpg',
      outputPath: '/a/doc.pdf',
      thumbnailPath: '/a/thumb.jpg',
      title: 'Document Scan',
      fileSizeBytes: 1234,
      extractedText: 'Hello',
    );

    final back = ProcessedItemModel.fromMap(
      ProcessedItemModel.fromEntity(item).toMap(),
    ).toEntity();

    expect(back.id, item.id);
    expect(back.type, item.type);
    expect(back.createdAt, item.createdAt);
    expect(back.originalPath, item.originalPath);
    expect(back.outputPath, item.outputPath);
    expect(back.thumbnailPath, item.thumbnailPath);
    expect(back.title, item.title);
    expect(back.fileSizeBytes, item.fileSizeBytes);
    expect(back.extractedText, item.extractedText);
  });

  test('reads old entries: unknown type and missing originalPath', () {
    final back = ProcessedItemModel.fromMap({
      'id': '1',
      'type': 'something-new',
      'createdAt': '2026-01-01T00:00:00.000',
      'outputPath': '/out.jpg',
      'thumbnailPath': '/thumb.jpg',
    }).toEntity();

    expect(back.type, ProcessingType.unknown);
    expect(back.originalPath, '');
    expect(back.hasExtractedText, isFalse);
  });
}
