import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nexus/core/image_compress.dart';

void main() {
  final png = img.encodePng(img.Image(width: 1200, height: 1600));
  final raw = Uint8List(300000)..setRange(0, png.length, png);
  test('other image purposes retain their default dimensions', () {
    expect(img.decodeImage(compressForFirestore(raw).bytes)!.height, 960);
    expect(
      img.decodeImage(compressForFirestore(raw, avatar: true).bytes)!.height,
      320,
    );
  });
  test('problem dimension override matches sync and isolate output', () async {
    final sync = compressForFirestore(
      raw,
      byteLimit: 180000,
      maxDimension: 1600,
    );
    final async = await compressForFirestoreAsync(
      raw,
      byteLimit: 180000,
      maxDimension: 1600,
    );
    expect(async.bytes, sync.bytes);
    expect(img.decodeImage(sync.bytes)!.height, 1600);
    expect(sync.bytes.length, lessThanOrEqualTo(180000));
  });
  test('already small images remain byte-identical with an override', () async {
    expect(
      (await compressForFirestoreAsync(
        png,
        byteLimit: 180000,
        maxDimension: 1600,
      )).bytes,
      png,
    );
  });
}
