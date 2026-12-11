import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/presentation/widgets/images/remote_image_provider.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';
import 'package:immich_mobile/utils/image_url_builder.dart';
import 'package:immich_mobile/widgets/glass/day_glow.dart';
import 'package:immich_mobile/widgets/glass/glass_surface.dart';
import 'package:immich_mobile/widgets/glass/glass_tile_frame.dart';
import 'package:intl/intl.dart';

final glassRemoteAssetCountProvider = FutureProvider<int?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return null;
  }
  final counts = await ref.watch(assetServiceProvider).getAssetCounts();
  return counts.$2;
});

class GlassSearchStatus extends StatefulWidget {
  const GlassSearchStatus({super.key, required this.searching, this.assetCount});

  final bool searching;
  final int? assetCount;

  @override
  State<GlassSearchStatus> createState() => _GlassSearchStatusState();
}

class _GlassSearchStatusState extends State<GlassSearchStatus> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = GlassTokens.of(context);
    final count = widget.assetCount;
    final label = !widget.searching
        ? ''
        : count == null
        ? 'sucht …'
        : 'durchsucht ${NumberFormat.decimalPattern('de').format(count)} Fotos …';
    if (label.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 0.35, end: 1).animate(_pulse),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: tokens.cyan, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: tokens.mono(context, size: 12)),
        ],
      ),
    );
  }
}

class GlassPeopleRow extends ConsumerWidget {
  const GlassPeopleRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(Store.people.all());
    return people.maybeWhen(
      data: (list) {
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        final tokens = GlassTokens.of(context);
        final shown = list.take(12).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle(title: 'Personen', count: list.length),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final person = shown[index];
                  return GestureDetector(
                    onTap: () => context.pushRoute(PersonRoute(person: person)),
                    child: SizedBox(
                      width: 64,
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: tokens.onGlass.withValues(alpha: 0.45), width: 1.5),
                            ),
                            child: CircleAvatar(
                              backgroundImage: RemoteImageProvider(
                                url: getFaceThumbnailUrl(person.id, updatedAt: person.updatedAt),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            person.name.isEmpty ? '…' : person.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: tokens.fontFamily, fontSize: 11, color: tokens.onGlass),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class GlassPlacesRow extends ConsumerWidget {
  const GlassPlacesRow({super.key, required this.onCity});

  final ValueChanged<String> onCity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(placesProvider);
    return places.maybeWhen(
      data: (list) {
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        final tokens = GlassTokens.of(context);
        final shown = list.take(8).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle(title: 'Orte', count: list.length),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final city = shown[index].$1;
                  return GestureDetector(
                    onTap: () => onCity(city),
                    child: SizedBox(
                      width: 140,
                      child: GlassTileFrame(
                        showCheck: false,
                        child: ColoredBox(
                          color: tokens.teal.withValues(alpha: 0.35),
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                city,
                                style: TextStyle(
                                  fontFamily: tokens.fontFamily,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.onGlass,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class GlassCategoryChips extends StatelessWidget {
  const GlassCategoryChips({super.key, required this.onChip});

  final void Function(String id) onChip;

  @override
  Widget build(BuildContext context) {
    const chips = [
      ('videos', 'Videos'),
      ('screenshots', 'Screenshots'),
      ('favorites', 'Favoriten'),
      ('recent', 'Kürzlich hinzugefügt'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final chip in chips)
            ActionChip(
              label: Text(chip.$2),
              onPressed: () => onChip(chip.$1),
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
              labelStyle: TextStyle(
                fontFamily: GlassTokens.of(context).fontFamily,
                color: GlassTokens.of(context).onGlass,
              ),
            ),
        ],
      ),
    );
  }
}

class GlassExampleSearches extends StatelessWidget {
  const GlassExampleSearches({super.key, required this.onExample});

  final ValueChanged<String> onExample;

  @override
  Widget build(BuildContext context) {
    final tokens = GlassTokens.of(context);
    const examples = ['Hund am Strand im Sommer', 'Sonnenuntergang', 'Leipzig'];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            'Wonach suchst du?',
            style: TextStyle(fontFamily: tokens.fontFamily, color: tokens.onGlass, fontSize: 16),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final example in examples)
                ActionChip(
                  label: Text(example),
                  onPressed: () => onExample(example),
                  backgroundColor: tokens.teal.withValues(alpha: 0.35),
                  labelStyle: TextStyle(color: tokens.onGlass, fontFamily: tokens.fontFamily),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class GlassSearchSkeleton extends StatelessWidget {
  const GlassSearchSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 8,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 5,
        crossAxisSpacing: 5,
      ),
      itemBuilder: (_, _) => const GlassTileFrame(showCheck: false, child: ColoredBox(color: Color(0xFF141414))),
    );
  }
}

class GlassSearchError extends StatelessWidget {
  const GlassSearchError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = GlassTokens.of(context);
    return GlassSurface(
      blur: false,
      radius: tokens.sheetRadius,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            'Suche fehlgeschlagen',
            style: TextStyle(fontFamily: tokens.fontFamily, color: tokens.onGlass),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text('Erneut versuchen', style: TextStyle(color: tokens.cyan)),
          ),
        ],
      ),
    );
  }
}

class SearchResultMosaic extends ConsumerWidget {
  const SearchResultMosaic({super.key, required this.assets, required this.onOpen});

  final List<BaseAsset> assets;
  final void Function(BaseAsset asset, int index) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (assets.isEmpty) {
      return const SizedBox.shrink();
    }
    final first = assets.first;
    final thumb = first is RemoteAsset ? first.thumbHash : null;
    final preview = assets.length > 5 ? assets.sublist(1, 5) : assets.sublist(1);
    final rest = assets.length > 5 ? assets.sublist(5) : const <BaseAsset>[];
    return DayGlow(
      thumbHash: thumb,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            SizedBox(
              height: 220,
              child: Row(
                children: [
                  Expanded(flex: 2, child: _tile(context, ref, first, 0)),
                  const SizedBox(width: 5),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        for (var row = 0; row < 2; row++) ...[
                          if (row == 1) const SizedBox(height: 5),
                          Expanded(
                            child: Row(
                              children: [
                                for (var col = 0; col < 2; col++) ...[
                                  if (col == 1) const SizedBox(width: 5),
                                  Expanded(child: _small(context, ref, preview, row * 2 + col)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (rest.isNotEmpty) ...[
              const SizedBox(height: 5),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: rest.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 5,
                  crossAxisSpacing: 5,
                ),
                itemBuilder: (context, index) => _tile(context, ref, rest[index], index + 5),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _small(BuildContext context, WidgetRef ref, List<BaseAsset> preview, int slot) {
    if (slot >= preview.length) {
      return const GlassTileFrame(showCheck: false, child: ColoredBox(color: Color(0xFF101010)));
    }
    return _tile(context, ref, preview[slot], slot + 1);
  }

  Widget _tile(BuildContext context, WidgetRef ref, BaseAsset asset, int index) {
    final selected = ref.watch(multiSelectProvider.select((state) => state.selectedAssets.contains(asset)));
    return GestureDetector(
      onTap: () => onOpen(asset, index),
      onLongPress: () => ref.read(multiSelectProvider.notifier).toggleAssetSelection(asset),
      child: GlassTileFrame(
        selected: selected,
        child: Thumbnail.fromAsset(asset: asset),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final tokens = GlassTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(fontFamily: tokens.fontFamily, fontWeight: FontWeight.w600, color: tokens.onGlass),
          ),
          const Spacer(),
          Text('$count', style: tokens.mono(context, size: 12)),
        ],
      ),
    );
  }
}
