import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/locked_folder.model.dart';
import 'package:immich_mobile/infrastructure/repositories/locked_folder_api.repository.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_copy.dart';
import 'package:immich_mobile/providers/api.provider.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';
import 'package:immich_mobile/widgets/glass/glass_surface.dart';

Future<void> offerLockedFolderAfterLock(BuildContext context, WidgetRef ref, List<String> assetIds) async {
  if (!context.mounted || assetIds.isEmpty) {
    return;
  }
  final repository = LockedFolderApiRepository(ref.read(apiServiceProvider));
  final List<GlassLockedFolder> folders;
  try {
    folders = await repository.list();
  } on LockedFolderRequestException {
    return;
  }
  if (!context.mounted) {
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => MoveToFolderSheet(
      folders: folders,
      onSkip: () => Navigator.pop(sheetContext),
      onSelect: (folder) async {
        final copy = LockedFolderCopy.of(sheetContext);
        try {
          await repository.move(folder.id, assetIds);
          if (sheetContext.mounted) {
            Navigator.pop(sheetContext);
          }
        } on LockedFolderRequestException catch (error) {
          if (!sheetContext.mounted) {
            return;
          }
          ScaffoldMessenger.of(sheetContext).showSnackBar(
            SnackBar(
              content: Text(error.failure == LockedFolderFailure.rejected ? copy.moveRejected : copy.moveFailed),
            ),
          );
        }
      },
      onCreate: () async {
        final copy = LockedFolderCopy.of(sheetContext);
        final controller = TextEditingController();
        final name = await showDialog<String>(
          context: sheetContext,
          builder: (dialogContext) => AlertDialog(
            title: Text(copy.newFolder),
            content: TextField(controller: controller, autofocus: true),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(copy.cancel)),
              TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(copy.save)),
            ],
          ),
        );
        if (name == null || name.isEmpty) {
          return;
        }
        try {
          final created = await repository.create(name);
          await repository.move(created.id, assetIds);
          if (sheetContext.mounted) {
            Navigator.pop(sheetContext);
          }
        } on LockedFolderRequestException catch (error) {
          if (!sheetContext.mounted) {
            return;
          }
          final copy = LockedFolderCopy.of(sheetContext);
          ScaffoldMessenger.of(sheetContext).showSnackBar(
            SnackBar(
              content: Text(error.failure == LockedFolderFailure.rejected ? copy.moveRejected : copy.moveFailed),
            ),
          );
        }
      },
    ),
  );
}

class MoveToFolderSheet extends StatelessWidget {
  const MoveToFolderSheet({
    super.key,
    required this.folders,
    required this.onSelect,
    required this.onCreate,
    this.onSkip,
  });

  final List<GlassLockedFolder> folders;
  final Future<void> Function(GlassLockedFolder folder) onSelect;
  final Future<void> Function() onCreate;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final copy = LockedFolderCopy.of(context);
    final tokens = GlassTokens.of(context);
    return SafeArea(
      child: GlassSurface(
        blur: false,
        radius: tokens.sheetRadius,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              copy.move,
              style: TextStyle(fontFamily: tokens.fontFamily, fontWeight: FontWeight.w600, color: tokens.onGlass),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: folders.length,
                itemBuilder: (context, index) {
                  final folder = folders[index];
                  return SizedBox(
                    height: 48,
                    child: ListTile(
                      key: Key('move-folder-${folder.id}'),
                      title: Text(folder.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Text(copy.count(folder.assetCount), style: tokens.mono(context, size: 12)),
                      onTap: () => onSelect(folder),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: 48,
              child: TextButton.icon(
                key: const Key('move-folder-create'),
                onPressed: onCreate,
                icon: const Icon(Icons.create_new_folder_outlined),
                label: Text(copy.newFolder),
              ),
            ),
            if (onSkip != null)
              SizedBox(
                height: 48,
                child: TextButton(key: const Key('move-folder-skip'), onPressed: onSkip, child: Text(copy.skip)),
              ),
          ],
        ),
      ),
    );
  }
}
