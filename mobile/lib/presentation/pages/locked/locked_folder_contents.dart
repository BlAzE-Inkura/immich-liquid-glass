import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/locked_folder.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/infrastructure/repositories/locked_folder_api.repository.dart';
import 'package:immich_mobile/presentation/actions/action.widget.dart';
import 'package:immich_mobile/presentation/actions/asset_debug.action.dart';
import 'package:immich_mobile/presentation/actions/delete.action.dart';
import 'package:immich_mobile/presentation/actions/download.action.dart';
import 'package:immich_mobile/presentation/actions/lock.action.dart';
import 'package:immich_mobile/presentation/actions/share.action.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_copy.dart';
import 'package:immich_mobile/presentation/pages/locked/move_to_folder_sheet.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/base_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.widget.dart';
import 'package:immich_mobile/providers/api.provider.dart';
import 'package:immich_mobile/providers/auth.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';
import 'package:immich_mobile/widgets/common/mesmerizing_sliver_app_bar.dart';

class LockedFolderContentsPage extends ConsumerStatefulWidget {
  const LockedFolderContentsPage({super.key, required this.folder, required this.onChanged});

  final GlassLockedFolder? folder;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<LockedFolderContentsPage> createState() => _LockedFolderContentsPageState();
}

class _LockedFolderContentsPageState extends ConsumerState<LockedFolderContentsPage> {
  List<BaseAsset> _assets = const [];
  bool _loading = true;

  LockedFolderApiRepository get _repository => LockedFolderApiRepository(ref.read(apiServiceProvider));

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    try {
      final ids = widget.folder == null
          ? await _repository.unassignedIds()
          : await _repository.assetIds(widget.folder!.id);
      final assets = await ref.read(driftProvider).timelineRepository.lockedAssetsByIds(user.id, ids);
      if (!mounted) {
        return;
      }
      setState(() {
        _assets = assets;
        _loading = false;
      });
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired && mounted) {
        await ref.read(authProvider.notifier).lockPinCode();
        if (mounted) {
          await context.router.replace(PinAuthRoute());
        }
      }
    }
  }

  Future<void> _move(BuildContext origin, List<String> ids, VoidCallback clearSelection) async {
    if (ids.isEmpty) {
      _tell(LockedFolderCopy.of(origin).moveFailed);
      return;
    }
    List<GlassLockedFolder> folders;
    try {
      folders = await _repository.list();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired && mounted) {
        await ref.read(authProvider.notifier).lockPinCode();
        if (mounted) {
          await context.router.replace(PinAuthRoute());
        }
        return;
      }
      if (!mounted) {
        return;
      }
      _tell(LockedFolderCopy.of(context).moveFailed);
      return;
    }
    if (!mounted) {
      return;
    }
    final currentId = widget.folder?.id;
    final choices = folders.where((folder) => folder.id != currentId).toList(growable: false);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => MoveToFolderSheet(
        folders: choices,
        onSelect: (folder) => _finishMove(sheetContext, () => _repository.move(folder.id, ids), clearSelection),
        onCreate: () async {
          final copy = LockedFolderCopy.of(sheetContext);
          final name = await _ask(sheetContext, copy);
          if (name == null || name.isEmpty || !sheetContext.mounted) {
            return;
          }
          try {
            final created = await _repository.create(name);
            if (!sheetContext.mounted) {
              return;
            }
            await _finishMove(sheetContext, () => _repository.move(created.id, ids), clearSelection);
          } on LockedFolderRequestException catch (error) {
            if (error.failure == LockedFolderFailure.sessionExpired && mounted) {
              await ref.read(authProvider.notifier).lockPinCode();
              if (mounted) {
                await context.router.replace(PinAuthRoute());
              }
              return;
            }
            _tell(copy.moveFailed);
          }
        },
      ),
    );
  }

  Future<void> _finishMove(BuildContext sheetContext, Future<void> Function() move, VoidCallback clearSelection) async {
    final copy = LockedFolderCopy.of(context);
    try {
      await move();
      if (sheetContext.mounted) {
        Navigator.pop(sheetContext);
      }
      clearSelection();
      await widget.onChanged();
      await _load();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired && mounted) {
        await ref.read(authProvider.notifier).lockPinCode();
        if (mounted) {
          await context.router.replace(PinAuthRoute());
        }
        return;
      }
      _tell(error.failure == LockedFolderFailure.rejected ? copy.moveRejected : copy.moveFailed);
    }
  }

  void _tell(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _remove(List<String> ids, VoidCallback clearSelection) async {
    final folder = widget.folder;
    if (folder == null || ids.isEmpty) {
      return;
    }
    try {
      await _repository.remove(folder.id, ids);
      clearSelection();
      await widget.onChanged();
      await _load();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired && mounted) {
        await ref.read(authProvider.notifier).lockPinCode();
        if (mounted) {
          await context.router.replace(PinAuthRoute());
        }
        return;
      }
      if (!mounted) {
        return;
      }
      _tell(LockedFolderCopy.of(context).moveFailed);
    }
  }

  Future<String?> _ask(BuildContext context, LockedFolderCopy copy) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(copy.newFolder),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(copy.cancel)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(copy.save)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = LockedFolderCopy.of(context);
    final title = widget.folder?.name ?? copy.unassigned;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_assets.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(child: Text(copy.emptyFolder, style: GlassTokens.of(context).mono(context))),
      );
    }
    return ProviderScope(
      overrides: [
        timelineServiceProvider.overrideWith((ref) {
          final service = ref
              .watch(timelineFactoryProvider)
              .fromAssetsWithBuckets(_assets, TimelineOrigin.lockedFolder);
          ref.onDispose(service.dispose);
          return service;
        }),
      ],
      child: Timeline(
        appBar: MesmerizingSliverAppBar(title: title),
        bottomSheet: BaseBottomSheet(
          initialChildSize: 0.4,
          maxChildSize: 0.5,
          shouldCloseOnMinExtent: false,
          actions: [
            const ActionColumnButton(action: ShareAction(source: .timeline)),
            const ActionColumnButton(action: DownloadAction(source: .timeline)),
            const ActionColumnButton(action: DeleteAction(source: .timeline)),
            const ActionColumnButton(action: LockAction(source: .timeline)),
            if (widget.folder != null)
              _ScopedAssetButton(
                icon: Icons.folder_off_outlined,
                label: copy.remove,
                onPressed: (ids, clear) => _remove(ids, clear),
              ),
            const ActionColumnButton(action: AssetDebugAction(source: .timeline)),
          ],
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: _ScopedAssetButton(
                    key: const Key('locked-folder-move'),
                    icon: Icons.drive_file_move_outlined,
                    label: copy.move,
                    filled: true,
                    onPressed: (ids, clear) => _move(context, ids, clear),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScopedAssetButton extends ConsumerWidget {
  const _ScopedAssetButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Future<void> Function(List<String> ids, VoidCallback clearSelection) onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final button = filled
        ? FilledButton.icon(onPressed: () => _run(context, ref), icon: Icon(icon), label: Text(label))
        : TextButton.icon(onPressed: () => _run(context, ref), icon: Icon(icon), label: Text(label));
    return SizedBox(height: 48, width: filled ? double.infinity : null, child: button);
  }

  void _run(BuildContext context, WidgetRef ref) {
    final ids = ref
        .read(multiSelectProvider)
        .selectedAssets
        .map((asset) => asset.remoteId ?? asset.id)
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(LockedFolderCopy.of(context).moveFailed)));
      return;
    }
    unawaited(onPressed(ids, () => ref.read(multiSelectProvider.notifier).reset()));
  }
}
