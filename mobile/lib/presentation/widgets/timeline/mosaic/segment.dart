import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/presentation/widgets/timeline/constants.dart';
import 'package:immich_mobile/presentation/widgets/timeline/fixed/row.dart';
import 'package:immich_mobile/presentation/widgets/timeline/fixed/segment.model.dart';
import 'package:immich_mobile/presentation/widgets/timeline/header.widget.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/layout.dart';
import 'package:immich_mobile/presentation/widgets/timeline/segment.model.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.state.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline_drag_region.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/widgets/glass/day_glow.dart';

class MosaicHighlightStore {
  static final Map<String, ValueNotifier<int>> _indexes = {};

  static String keyFor(int firstAssetIndex, int assetCount) => '$firstAssetIndex:$assetCount';

  static ValueNotifier<int> of(String key) => _indexes.putIfAbsent(key, () => ValueNotifier<int>(0));

  static void publish(String key, int index) {
    final notifier = of(key);
    if (notifier.value != index) {
      notifier.value = index;
    }
  }
}

class MosaicSegment extends Segment {
  final double tileHeight;
  final int columnCount;
  final int blockSize;
  final int restRows;
  final double headExtent;
  final bool highlightOnRight;

  const MosaicSegment({
    required super.firstIndex,
    required super.lastIndex,
    required super.startOffset,
    required super.endOffset,
    required super.firstAssetIndex,
    required super.bucket,
    required this.tileHeight,
    required this.columnCount,
    required super.headerExtent,
    required super.spacing,
    required super.header,
    required this.blockSize,
    required this.restRows,
    required this.headExtent,
    required this.highlightOnRight,
  });

  @override
  double indexToLayoutOffset(int index) {
    if (index <= firstIndex) {
      return startOffset;
    }
    final restRow = index - firstIndex - 1;
    if (restRow >= restRows) {
      return endOffset;
    }
    return startOffset + headExtent + spacing + restRow * (tileHeight + spacing);
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) {
    if (scrollOffset < startOffset + headExtent || restRows == 0) {
      return firstIndex;
    }
    final into = scrollOffset - (startOffset + headExtent + spacing);
    if (into < 0) {
      return firstIndex;
    }
    final row = (into / (tileHeight + spacing)).floor().clamp(0, restRows - 1);
    return firstIndex + 1 + row;
  }

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) {
    if (restRows == 0 || scrollOffset <= startOffset + headExtent) {
      return firstIndex;
    }
    final into = scrollOffset - (startOffset + headExtent);
    final row = (into / (tileHeight + spacing)).ceil() - 1;
    return (firstIndex + 1 + row).clamp(firstIndex, lastIndex);
  }

  @override
  int assetIndexForChild(int childIndex, int columnCount) {
    if (childIndex <= firstIndex) {
      return firstAssetIndex;
    }
    final restRow = childIndex - firstIndex - 1;
    return firstAssetIndex + blockSize + restRow * this.columnCount;
  }

  @override
  int childIndexForAsset(int assetIndex, int columnCount) {
    final relative = assetIndex - firstAssetIndex;
    if (relative < blockSize) {
      return firstIndex;
    }
    final restRow = ((relative - blockSize) / this.columnCount).floor();
    return (firstIndex + 1 + restRow).clamp(firstIndex, lastIndex);
  }

  @override
  Widget builder(BuildContext context, int index) {
    if (index == firstIndex) {
      return MosaicDayHead(segment: this);
    }
    return MosaicRestRow(segment: this, restRow: index - firstIndex - 1);
  }
}

class MosaicDayHead extends ConsumerStatefulWidget {
  const MosaicDayHead({super.key, required this.segment});

  final MosaicSegment segment;

  @override
  ConsumerState<MosaicDayHead> createState() => _MosaicDayHeadState();
}

class _MosaicDayHeadState extends ConsumerState<MosaicDayHead> {
  List<BaseAsset>? _assets;
  int _highlight = 0;
  ({Color primary, Color secondary})? _colors;
  bool _loading = false;

  MosaicSegment get segment => widget.segment;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final timeline = ref.read(timelineServiceProvider);
    final start = segment.firstAssetIndex;
    final count = segment.bucket.assetCount;
    if (timeline.hasRange(start, count)) {
      _apply(timeline.getAssets(start, count));
      return;
    }
    if (_loading) {
      return;
    }
    _loading = true;
    unawaited(
      timeline.loadAssets(start, count).then((assets) {
        if (!mounted) {
          return;
        }
        setState(() {
          _loading = false;
          _apply(assets);
        });
      }),
    );
  }

  void _apply(List<BaseAsset> assets) {
    _assets = assets;
    _highlight = selectMosaicHighlight([
      for (final asset in assets)
        MosaicCandidate(
          isFavorite: asset.isFavorite,
          isVideo: asset.isVideo,
          isScreenshot: glassIsScreenshotName(asset.name),
          createdAt: asset.createdAt,
        ),
    ]);
    final key = MosaicHighlightStore.keyFor(segment.firstAssetIndex, segment.bucket.assetCount);
    MosaicHighlightStore.publish(key, _highlight);
    final highlightAsset = assets.isEmpty ? null : assets[_highlight.clamp(0, assets.length - 1)];
    final hash = highlightAsset is RemoteAsset ? highlightAsset.thumbHash : null;
    _colors = GlassGlowCache.resolve(key, hash);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(timelineStateProvider.select((state) => state.recommendDeferredLoading)) && _assets == null) {
      return _placeholder();
    }
    if (_assets == null) {
      _load();
      return _placeholder();
    }

    final rects = mosaicSlotRects(
      columnCount: segment.columnCount,
      tile: segment.tileHeight,
      spacing: segment.spacing,
      highlightOnRight: segment.highlightOnRight,
    );
    final assets = _assets!;
    return DayGlow(
      colors: _colors,
      smooth: true,
      primaryCenter: segment.highlightOnRight ? const Alignment(0.65, -0.15) : const Alignment(-0.65, -0.15),
      secondaryCenter: segment.highlightOnRight ? const Alignment(-0.2, 0.9) : const Alignment(0.45, 0.9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TimelineHeader(
            bucket: segment.bucket,
            header: segment.header,
            height: segment.headerExtent,
            assetOffset: segment.firstAssetIndex,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kTimelineHorizontalMargin),
            child: SizedBox(
              height: (2 * segment.tileHeight) + segment.spacing,
              width: double.infinity,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var slot = 0; slot < rects.length && slot < segment.blockSize; slot++)
                    Positioned(
                      left: rects[slot].left,
                      top: rects[slot].top,
                      width: rects[slot].width,
                      height: rects[slot].height,
                      child: _slot(assets, slot, rects[slot]),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(List<BaseAsset> assets, int slot, MosaicSlotRect rect) {
    final relative = mosaicDisplayIndex(slot, _highlight, segment.bucket.assetCount);
    if (relative < 0 || relative >= assets.length) {
      return const ColoredBox(color: Color(0xFF101010));
    }
    final asset = assets[relative];
    final assetIndex = segment.firstAssetIndex + relative;
    final timeline = ref.read(timelineServiceProvider);
    final highlight = slot == 0;
    return TimelineDragRegion(
      child: TimelineAssetIndexWrapper(
        assetIndex: assetIndex,
        segmentIndex: 0,
        child: TimelineAssetTile(
          key: ValueKey(Object.hash(asset.heroTag, assetIndex, timeline.hashCode)),
          asset: asset,
          assetIndex: assetIndex,
          size: Size(rect.width, rect.height),
          forcedRemoteSize: highlight ? const Size.square(640) : null,
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TimelineHeader(
          bucket: segment.bucket,
          header: segment.header,
          height: segment.headerExtent,
          assetOffset: segment.firstAssetIndex,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kTimelineHorizontalMargin),
          child: SizedBox(
            height: (2 * segment.tileHeight) + segment.spacing,
            child: const ColoredBox(color: Color(0xFF101010)),
          ),
        ),
      ],
    );
  }
}

class MosaicRestRow extends ConsumerWidget {
  const MosaicRestRow({super.key, required this.segment, required this.restRow});

  final MosaicSegment segment;
  final int restRow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = MosaicHighlightStore.keyFor(segment.firstAssetIndex, segment.bucket.assetCount);
    return ValueListenableBuilder<int>(
      valueListenable: MosaicHighlightStore.of(key),
      builder: (context, highlight, _) {
        final slotStart = segment.blockSize + restRow * segment.columnCount;
        final count = math.min(segment.columnCount, segment.bucket.assetCount - slotStart);
        final timeline = ref.watch(timelineServiceProvider);
        if (ref.watch(timelineStateProvider.select((state) => state.recommendDeferredLoading)) &&
            !timeline.hasRange(segment.firstAssetIndex + slotStart, count)) {
          return _boxes(count);
        }
        return _row(context, timeline, highlight, slotStart, count);
      },
    );
  }

  Widget _row(BuildContext context, TimelineService timeline, int highlight, int slotStart, int count) {
    final children = <Widget>[];
    for (var i = 0; i < count; i++) {
      final relative = mosaicDisplayIndex(slotStart + i, highlight, segment.bucket.assetCount);
      final assetIndex = segment.firstAssetIndex + relative;
      final asset = timeline.getAssetSafe(assetIndex);
      if (asset == null) {
        children.add(const ColoredBox(color: Color(0xFF101010)));
        continue;
      }
      children.add(
        TimelineAssetIndexWrapper(
          assetIndex: assetIndex,
          segmentIndex: 0,
          child: TimelineAssetTile(
            key: ValueKey(Object.hash(asset.heroTag, assetIndex, timeline.hashCode)),
            asset: asset,
            assetIndex: assetIndex,
            size: Size.square(segment.tileHeight),
          ),
        ),
      );
    }
    if (!timeline.hasRange(segment.firstAssetIndex + slotStart, count)) {
      unawaited(timeline.loadAssets(segment.firstAssetIndex + slotStart, count));
    }
    return TimelineDragRegion(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kTimelineHorizontalMargin),
        child: TimelineRow.fixed(
          dimension: segment.tileHeight,
          spacing: segment.spacing,
          textDirection: Directionality.of(context),
          children: children,
        ),
      ),
    );
  }

  Widget _boxes(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kTimelineHorizontalMargin),
      child: TimelineRow.fixed(
        dimension: segment.tileHeight,
        spacing: segment.spacing,
        textDirection: TextDirection.ltr,
        children: List.filled(count, const ColoredBox(color: Color(0xFF101010))),
      ),
    );
  }
}
