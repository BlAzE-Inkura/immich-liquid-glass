import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:intl/intl.dart';

const int kMosaicMinColumns = 3;
const int kMosaicMaxColumns = 4;

class MosaicCandidate {
  const MosaicCandidate({
    required this.isFavorite,
    required this.isVideo,
    required this.isScreenshot,
    required this.createdAt,
  });

  final bool isFavorite;
  final bool isVideo;
  final bool isScreenshot;
  final DateTime createdAt;
}

class MosaicSlotRect {
  const MosaicSlotRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;
}

bool glassIsScreenshotName(String name) {
  final lower = name.toLowerCase();
  return lower.contains('screenshot') || lower.contains('screen shot') || lower.contains('bildschirmfoto');
}

/// Favorite, otherwise the newest still photo, otherwise the first asset.
int selectMosaicHighlight(List<MosaicCandidate> assets) {
  if (assets.isEmpty) {
    return 0;
  }
  var favorite = -1;
  var photo = -1;
  for (var i = 0; i < assets.length; i++) {
    final asset = assets[i];
    if (asset.isFavorite && (favorite < 0 || asset.createdAt.isAfter(assets[favorite].createdAt))) {
      favorite = i;
    }
    if (!asset.isVideo && !asset.isScreenshot && (photo < 0 || asset.createdAt.isAfter(assets[photo].createdAt))) {
      photo = i;
    }
  }
  if (favorite >= 0) {
    return favorite;
  }
  if (photo >= 0) {
    return photo;
  }
  return 0;
}

/// Chronological index shown in [slot] after swapping the highlight into slot 0.
int mosaicDisplayIndex(int slot, int highlight, int assetCount) {
  if (slot < 0 || slot >= assetCount) {
    return slot;
  }
  if (highlight <= 0 || highlight >= assetCount) {
    return slot;
  }
  if (slot == 0) {
    return highlight;
  }
  if (slot == highlight) {
    return 0;
  }
  return slot;
}

int mosaicBlockSize(int columnCount) => columnCount >= kMosaicMaxColumns ? 5 : 3;

bool usesMosaic({required int assetCount, required int columnCount, required GroupAssetsBy groupBy}) {
  if (groupBy == GroupAssetsBy.month || groupBy == GroupAssetsBy.none) {
    return false;
  }
  if (columnCount < kMosaicMinColumns || columnCount > kMosaicMaxColumns) {
    return false;
  }
  return assetCount >= mosaicBlockSize(columnCount);
}

int mosaicRestRows(int assetCount, int columnCount) {
  final rest = assetCount - mosaicBlockSize(columnCount);
  if (rest <= 0) {
    return 0;
  }
  return (rest / columnCount).ceil();
}

/// Height from the asset count alone: header + block + the remaining rows.
double mosaicSegmentExtent({
  required int assetCount,
  required int columnCount,
  required double header,
  required double tile,
  required double spacing,
  required bool mosaic,
}) {
  if (!mosaic) {
    final rows = assetCount <= 0 ? 0 : (assetCount / columnCount).ceil();
    if (rows == 0) {
      return header;
    }
    return header + (tile * rows) + spacing * (rows - 1);
  }
  final restRows = mosaicRestRows(assetCount, columnCount);
  return header + (2 * tile) + spacing + restRows * (tile + spacing);
}

List<MosaicSlotRect> mosaicSlotRects({
  required int columnCount,
  required double tile,
  required double spacing,
  required bool highlightOnRight,
}) {
  final smallCount = columnCount >= kMosaicMaxColumns ? 4 : 2;
  final smallColumns = columnCount >= kMosaicMaxColumns ? 2 : 1;
  final highlightWidth = (2 * tile) + spacing;
  final highlightX = highlightOnRight ? (columnCount - 2) * (tile + spacing) : 0.0;
  final smallOriginX = highlightOnRight ? 0.0 : highlightWidth + spacing;
  return [
    MosaicSlotRect(highlightX, 0, highlightWidth, highlightWidth),
    for (var i = 0; i < smallCount; i++)
      MosaicSlotRect(
        smallOriginX + (i % smallColumns) * (tile + spacing),
        (i ~/ smallColumns) * (tile + spacing),
        tile,
        tile,
      ),
  ];
}

bool mosaicHighlightOnRight(Bucket bucket) => bucket is TimeBucket && bucket.date.day.isOdd;

String glassDayTitle(DateTime date, {DateTime? now, String languageCode = 'en'}) {
  final local = date.toLocal();
  final clock = (now ?? DateTime.now()).toLocal();
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(clock.year, clock.month, clock.day);
  final delta = today.difference(day).inDays;
  final german = languageCode.startsWith('de');
  if (delta == 0) {
    return german ? 'Heute' : 'Today';
  }
  if (delta == 1) {
    return german ? 'Gestern' : 'Yesterday';
  }
  return DateFormat('EEE, d. MMM', languageCode).format(local);
}

String glassAssetCountLabel(int count, String languageCode) {
  final german = languageCode.startsWith('de');
  if (count == 1) {
    return german ? '1 Foto' : '1 photo';
  }
  return german ? '$count Fotos' : '$count photos';
}
