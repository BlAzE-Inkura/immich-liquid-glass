import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/locked_folder.model.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_copy.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';
import 'package:immich_mobile/widgets/glass/glass_surface.dart';
import 'package:immich_mobile/widgets/glass/glass_tile_frame.dart';

class LockedFolderOverview extends StatelessWidget {
  const LockedFolderOverview({
    super.key,
    required this.folders,
    required this.unassignedCount,
    required this.covers,
    required this.onOpen,
    required this.onOpenUnassigned,
    required this.onCreate,
    required this.onRename,
    required this.onDelete,
    required this.onCover,
  });

  final List<GlassLockedFolder> folders;
  final int unassignedCount;
  final Map<String, BaseAsset> covers;
  final ValueChanged<GlassLockedFolder> onOpen;
  final VoidCallback onOpenUnassigned;
  final VoidCallback onCreate;
  final ValueChanged<GlassLockedFolder> onRename;
  final ValueChanged<GlassLockedFolder> onDelete;
  final ValueChanged<GlassLockedFolder> onCover;

  @override
  Widget build(BuildContext context) {
    final copy = LockedFolderCopy.of(context);
    final tokens = GlassTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  if (folders.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 48, 24, 16),
                        child: Column(
                          children: [
                            Icon(Icons.folder_outlined, color: tokens.cyan, size: 42),
                            const SizedBox(height: 12),
                            Text(
                              copy.emptyTitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: tokens.fontFamily,
                                fontWeight: FontWeight.w600,
                                fontSize: 20,
                                color: tokens.onGlass,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              copy.emptyBody,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: tokens.fontFamily, color: tokens.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.82,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _FolderTile(
                          folder: folders[index],
                          cover: covers[folders[index].coverAssetId],
                          onOpen: () => onOpen(folders[index]),
                          onRename: () => onRename(folders[index]),
                          onDelete: () => onDelete(folders[index]),
                          onCover: () => onCover(folders[index]),
                        ),
                        childCount: folders.length,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    sliver: SliverToBoxAdapter(
                      child: _UnassignedTile(count: unassignedCount, onTap: onOpenUnassigned),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  key: const Key('locked-folder-create'),
                  onPressed: onCreate,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(copy.create),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({
    required this.folder,
    required this.cover,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
    required this.onCover,
  });

  final GlassLockedFolder folder;
  final BaseAsset? cover;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onCover;

  @override
  Widget build(BuildContext context) {
    final tokens = GlassTokens.of(context);
    final copy = LockedFolderCopy.of(context);
    return GlassSurface(
      blur: false,
      radius: tokens.tileRadius,
      child: InkWell(
        key: Key('locked-folder-${folder.id}'),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: GlassTileFrame(
                showCheck: false,
                child: cover == null
                    ? ColoredBox(color: tokens.teal.withValues(alpha: 0.45))
                    : Thumbnail.fromAsset(asset: cover, size: const Size(240, 240)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: tokens.fontFamily,
                            fontWeight: FontWeight.w600,
                            color: tokens.onGlass,
                          ),
                        ),
                        Text(copy.count(folder.assetCount), style: tokens.mono(context, size: 12)),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: PopupMenuButton<String>(
                      tooltip: copy.rename,
                      iconSize: 22,
                      onSelected: (value) {
                        switch (value) {
                          case 'rename':
                            onRename();
                          case 'cover':
                            onCover();
                          case 'delete':
                            onDelete();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(value: 'rename', child: Text(copy.rename)),
                        PopupMenuItem(value: 'cover', child: Text(copy.cover)),
                        PopupMenuItem(value: 'delete', child: Text(copy.delete)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnassignedTile extends StatelessWidget {
  const _UnassignedTile({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = GlassTokens.of(context);
    final copy = LockedFolderCopy.of(context);
    return SizedBox(
      height: 72,
      child: GlassSurface(
        blur: false,
        child: InkWell(
          key: const Key('locked-folder-unassigned'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(Icons.folder_off_outlined, color: tokens.cyan),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    copy.unassigned,
                    style: TextStyle(fontFamily: tokens.fontFamily, fontWeight: FontWeight.w600, color: tokens.onGlass),
                  ),
                ),
                Text(copy.count(count), style: tokens.mono(context, size: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
