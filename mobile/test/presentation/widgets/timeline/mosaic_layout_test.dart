import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/layout.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/segment.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/segment_builder.dart';
import 'package:immich_mobile/presentation/widgets/timeline/segment_builder.dart';

void main() {
  test('segment height comes only from the asset count', () {
    const header = 80.0;
    const tile = 40.0;
    const spacing = 5.0;

    expect(
      mosaicSegmentExtent(assetCount: 5, columnCount: 4, header: header, tile: tile, spacing: spacing, mosaic: true),
      header + (2 * tile) + spacing,
    );
    expect(
      mosaicSegmentExtent(assetCount: 9, columnCount: 4, header: header, tile: tile, spacing: spacing, mosaic: true),
      header + (2 * tile) + spacing + 1 * (tile + spacing),
    );
    expect(
      mosaicSegmentExtent(assetCount: 3, columnCount: 3, header: header, tile: tile, spacing: spacing, mosaic: true),
      header + (2 * tile) + spacing,
    );
    expect(
      mosaicSegmentExtent(assetCount: 4, columnCount: 4, header: header, tile: tile, spacing: spacing, mosaic: false),
      header + tile,
    );
    expect(usesMosaic(assetCount: 2, columnCount: 4, groupBy: GroupAssetsBy.day), isFalse);
    expect(usesMosaic(assetCount: 8, columnCount: 2, groupBy: GroupAssetsBy.day), isFalse);
    expect(usesMosaic(assetCount: 8, columnCount: 5, groupBy: GroupAssetsBy.day), isFalse);
    expect(usesMosaic(assetCount: 8, columnCount: 4, groupBy: GroupAssetsBy.month), isFalse);
    expect(usesMosaic(assetCount: 8, columnCount: 4, groupBy: GroupAssetsBy.day), isTrue);
  });

  test('highlight prefers the newest favorite, then a still photo, then the first asset', () {
    final older = DateTime(2026, 1, 1);
    final newer = DateTime(2026, 6, 1);
    expect(
      selectMosaicHighlight([
        MosaicCandidate(isFavorite: true, isVideo: false, isScreenshot: false, createdAt: older),
        MosaicCandidate(isFavorite: true, isVideo: false, isScreenshot: false, createdAt: newer),
      ]),
      1,
    );
    expect(
      selectMosaicHighlight([
        MosaicCandidate(isFavorite: false, isVideo: true, isScreenshot: false, createdAt: newer),
        MosaicCandidate(isFavorite: false, isVideo: false, isScreenshot: true, createdAt: newer),
        MosaicCandidate(isFavorite: false, isVideo: false, isScreenshot: false, createdAt: older),
      ]),
      2,
    );
    expect(
      selectMosaicHighlight([MosaicCandidate(isFavorite: false, isVideo: true, isScreenshot: false, createdAt: newer)]),
      0,
    );
    expect(glassIsScreenshotName('Screenshot_2026.png'), isTrue);
    expect(glassIsScreenshotName('IMG_0001.jpg'), isFalse);
  });

  test('highlight swap exchanges only the highlight slot and the chosen asset', () {
    expect(mosaicDisplayIndex(0, 4, 10), 4);
    expect(mosaicDisplayIndex(4, 4, 10), 0);
    expect(mosaicDisplayIndex(1, 4, 10), 1);
    expect(mosaicDisplayIndex(3, 4, 10), 3);
    expect(mosaicDisplayIndex(0, 0, 10), 0);
  });

  test('scrubber offsets chain and the last child ends on the segment boundary', () {
    final segments = MosaicSegmentBuilder(
      buckets: [
        TimeBucket(date: DateTime(2026, 12, 2), assetCount: 5),
        TimeBucket(date: DateTime(2026, 12, 3), assetCount: 9),
        TimeBucket(date: DateTime(2026, 12, 4), assetCount: 2),
      ],
      tileHeight: 40,
      columnCount: 4,
      spacing: 5,
      groupBy: GroupAssetsBy.day,
    ).generate();

    expect(segments[1].startOffset, segments[0].endOffset);
    expect(segments[2].startOffset, segments[1].endOffset);

    final firstHeader = SegmentBuilder.headerExtent(HeaderType.monthAndDay);
    expect(
      segments[0].endOffset - segments[0].startOffset,
      mosaicSegmentExtent(assetCount: 5, columnCount: 4, header: firstHeader, tile: 40, spacing: 5, mosaic: true),
    );
    expect(segments[0].indexToLayoutOffset(segments[0].lastIndex + 1), segments[0].endOffset);

    final mosaic = segments[1] as MosaicSegment;
    expect(mosaic.highlightOnRight, isTrue);
    expect(mosaic.assetIndexForChild(mosaic.firstIndex, 4), mosaic.firstAssetIndex);
    expect(mosaic.childIndexForAsset(mosaic.firstAssetIndex + mosaic.blockSize, 4), mosaic.firstIndex + 1);
    expect(mosaicDisplayIndex(0, 6, 9), 6);
  });
}
