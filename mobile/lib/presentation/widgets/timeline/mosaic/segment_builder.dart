import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/presentation/widgets/timeline/fixed/segment.model.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/layout.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/segment.dart';
import 'package:immich_mobile/presentation/widgets/timeline/segment.model.dart';
import 'package:immich_mobile/presentation/widgets/timeline/segment_builder.dart';

class MosaicSegmentBuilder extends SegmentBuilder {
  final double tileHeight;
  final int columnCount;

  const MosaicSegmentBuilder({
    required super.buckets,
    required this.tileHeight,
    required this.columnCount,
    super.spacing,
    super.groupBy,
  });

  List<Segment> generate() {
    final segments = <Segment>[];
    var firstIndex = 0;
    var startOffset = 0.0;
    var assetIndex = 0;
    DateTime? previousDate;

    for (final bucket in buckets) {
      final header = switch (groupBy) {
        GroupAssetsBy.month => HeaderType.month,
        GroupAssetsBy.day || GroupAssetsBy.auto =>
          bucket is TimeBucket && bucket.date.month != previousDate?.month ? HeaderType.monthAndDay : HeaderType.day,
        GroupAssetsBy.none => HeaderType.none,
      };
      final headerExtent = SegmentBuilder.headerExtent(header);
      final mosaic = usesMosaic(assetCount: bucket.assetCount, columnCount: columnCount, groupBy: groupBy);
      final extent = mosaicSegmentExtent(
        assetCount: bucket.assetCount,
        columnCount: columnCount,
        header: headerExtent,
        tile: tileHeight,
        spacing: spacing,
        mosaic: mosaic,
      );

      if (!mosaic) {
        final rows = bucket.assetCount <= 0 ? 0 : (bucket.assetCount / columnCount).ceil();
        final segment = FixedSegment(
          firstIndex: firstIndex,
          lastIndex: firstIndex + rows,
          startOffset: startOffset,
          endOffset: startOffset + extent,
          firstAssetIndex: assetIndex,
          bucket: bucket,
          tileHeight: tileHeight,
          columnCount: columnCount,
          headerExtent: headerExtent,
          spacing: spacing,
          header: header,
        );
        segments.add(segment);
        firstIndex = segment.lastIndex + 1;
      } else {
        final restRows = mosaicRestRows(bucket.assetCount, columnCount);
        final segment = MosaicSegment(
          firstIndex: firstIndex,
          lastIndex: firstIndex + restRows,
          startOffset: startOffset,
          endOffset: startOffset + extent,
          firstAssetIndex: assetIndex,
          bucket: bucket,
          tileHeight: tileHeight,
          columnCount: columnCount,
          headerExtent: headerExtent,
          spacing: spacing,
          header: header,
          blockSize: mosaicBlockSize(columnCount),
          restRows: restRows,
          headExtent: headerExtent + (2 * tileHeight) + spacing,
          highlightOnRight: mosaicHighlightOnRight(bucket),
        );
        segments.add(segment);
        firstIndex = segment.lastIndex + 1;
      }

      startOffset += extent;
      assetIndex += bucket.assetCount;
      if (bucket is TimeBucket) {
        previousDate = bucket.date;
      }
    }
    return segments;
  }
}
