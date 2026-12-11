import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/presentation/widgets/timeline/mosaic/layout.dart';
import 'package:immich_mobile/providers/haptic_feedback.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';

class TimelineHeader extends HookWidget {
  final Bucket bucket;
  final HeaderType header;
  final double height;
  final int assetOffset;

  const TimelineHeader({
    super.key,
    required this.bucket,
    required this.header,
    required this.height,
    required this.assetOffset,
  });

  String _formatMonth(DateTime date) {
    final formatter = date.year == DateTime.now().year
        ? DateFormat.MMMM(resolvedDateTimeLocale())
        : DateFormat.yMMMM(resolvedDateTimeLocale());
    return formatter.format(date);
  }

  @override
  Widget build(BuildContext context) {
    if (bucket is! TimeBucket || header == HeaderType.none) {
      return const SizedBox.shrink();
    }

    final date = (bucket as TimeBucket).date;
    final isMonthHeader = header == HeaderType.month || header == HeaderType.monthAndDay;
    final isDayHeader = header == HeaderType.day || header == HeaderType.monthAndDay;

    return Padding(
      padding: EdgeInsets.only(top: isMonthHeader ? 8.0 : 0.0, left: 12.0, right: 12.0),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (isMonthHeader)
              Row(
                children: [
                  Text(
                    toBeginningOfSentenceCase(_formatMonth(date)),
                    style: context.textTheme.labelLarge?.copyWith(fontSize: 24),
                  ),
                  const Spacer(),
                  if (header != HeaderType.monthAndDay) _BulkSelectIconButton(bucket: bucket, assetOffset: assetOffset),
                ],
              ),
            if (isDayHeader)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          glassDayTitle(date, languageCode: Localizations.localeOf(context).languageCode),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: GlassTokens.of(context).fontFamily,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: GlassTokens.of(context).onGlass,
                          ),
                        ),
                        _DayMeta(bucket: bucket, assetOffset: assetOffset),
                      ],
                    ),
                  ),
                  _BulkSelectIconButton(bucket: bucket, assetOffset: assetOffset),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DayMeta extends ConsumerWidget {
  const _DayMeta({required this.bucket, required this.assetOffset});

  final Bucket bucket;
  final int assetOffset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String? city;
    final service = ref.watch(timelineServiceProvider);
    if (service.hasRange(assetOffset, bucket.assetCount)) {
      for (final asset in service.getAssets(assetOffset, bucket.assetCount)) {
        if (asset is RemoteAssetExif) {
          final name = asset.exifInfo.city;
          if (name != null && name.isNotEmpty) {
            city = name;
            break;
          }
        }
      }
    }
    final language = Localizations.localeOf(context).languageCode;
    final count = glassAssetCountLabel(bucket.assetCount, language);
    return Text(
      city == null ? count : '$city · $count',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GlassTokens.of(context).mono(context, size: 12),
    );
  }
}

class _BulkSelectIconButton extends ConsumerWidget {
  final Bucket bucket;
  final int assetOffset;

  const _BulkSelectIconButton({required this.bucket, required this.assetOffset});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<BaseAsset> bucketAssets;
    try {
      bucketAssets = ref.watch(timelineServiceProvider).getAssets(assetOffset, bucket.assetCount);
    } catch (e) {
      bucketAssets = <BaseAsset>[];
    }

    final isReadonlyModeEnabled = ref.watch(readonlyModeProvider);
    final isAllSelected = ref.watch(
      multiSelectProvider.select(
        (state) => bucketAssets.isNotEmpty && bucketAssets.every(state.selectedAssets.contains),
      ),
    );

    return isReadonlyModeEnabled
        ? const SizedBox.shrink()
        : IconButton(
            onPressed: () {
              unawaited(ref.read(multiSelectProvider.notifier).toggleBucketSelection(assetOffset, bucket.assetCount));
              ref.read(hapticFeedbackProvider.notifier).heavyImpact();
            },
            icon: isAllSelected
                ? Icon(Icons.check_circle_rounded, size: 26, color: context.primaryColor)
                : Icon(Icons.check_circle_outline_rounded, size: 26, color: context.colorScheme.onSurfaceSecondary),
          );
  }
}
