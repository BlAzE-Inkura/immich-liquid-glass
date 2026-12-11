import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/locked_folder.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/infrastructure/repositories/locked_folder_api.repository.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_contents.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_copy.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_overview.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_screen_secure.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/locked_folder_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.widget.dart';
import 'package:immich_mobile/providers/api.provider.dart';
import 'package:immich_mobile/providers/auth.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/mesmerizing_sliver_app_bar.dart';

@RoutePage()
class LockedFolderPage extends ConsumerStatefulWidget {
  const LockedFolderPage({super.key});

  @override
  ConsumerState<LockedFolderPage> createState() => _LockedFolderPageState();
}

class _LockedFolderPageState extends ConsumerState<LockedFolderPage> with WidgetsBindingObserver {
  bool _showOverlay = false;
  bool _loading = true;
  bool _unsupported = false;
  List<GlassLockedFolder> _folders = const [];
  int _unassignedCount = 0;
  Map<String, BaseAsset> _covers = const {};

  LockedFolderApiRepository get _repository => LockedFolderApiRepository(ref.read(apiServiceProvider));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(setLockedScreenSecure(true));
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(setLockedScreenSecure(false));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) {
      return;
    }
    if (state == AppLifecycleState.paused) {
      unawaited(ref.read(authProvider.notifier).lockPinCode());
      unawaited(context.navigateTo(const TabShellRoute()));
      return;
    }
    setState(() => _showOverlay = state != AppLifecycleState.resumed);
  }

  Future<void> _load() async {
    try {
      final folders = await _repository.list();
      final unassigned = await _repository.unassignedIds();
      final covers = await _coversFor(folders);
      if (!mounted) {
        return;
      }
      setState(() {
        _folders = folders;
        _unassignedCount = unassigned.length;
        _covers = covers;
        _unsupported = false;
        _loading = false;
      });
    } on LockedFolderRequestException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.failure == LockedFolderFailure.missing) {
        setState(() {
          _unsupported = true;
          _loading = false;
        });
        return;
      }
      if (error.failure == LockedFolderFailure.sessionExpired) {
        await _returnToPin();
        return;
      }
      setState(() => _loading = false);
    }
  }

  Future<Map<String, BaseAsset>> _coversFor(List<GlassLockedFolder> folders) async {
    final user = ref.read(currentUserProvider);
    final ids = folders.map((folder) => folder.coverAssetId).whereType<String>().toList(growable: false);
    if (user == null || ids.isEmpty) {
      return const {};
    }
    final assets = await ref.read(driftProvider).timelineRepository.lockedAssetsByIds(user.id, ids);
    return {for (final asset in assets) asset.remoteId ?? asset.id: asset};
  }

  Future<void> _returnToPin() async {
    await ref.read(authProvider.notifier).lockPinCode();
    if (!mounted) {
      return;
    }
    await context.router.replace(PinAuthRoute());
  }

  Future<String?> _askName({String initial = ''}) {
    final copy = LockedFolderCopy.of(context);
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(copy.create),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: copy.nameHint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(copy.cancel)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(copy.save)),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final name = await _askName();
    if (name == null || name.isEmpty) {
      return;
    }
    try {
      await _repository.create(name);
      await _load();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired) {
        await _returnToPin();
      }
    }
  }

  Future<void> _rename(GlassLockedFolder folder) async {
    final name = await _askName(initial: folder.name);
    if (name == null || name.isEmpty) {
      return;
    }
    try {
      await _repository.rename(folder.id, name);
      await _load();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired) {
        await _returnToPin();
      }
    }
  }

  Future<void> _delete(GlassLockedFolder folder) async {
    final copy = LockedFolderCopy.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(copy.deleteTitle),
        content: Text(copy.deleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(copy.cancel)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(copy.confirm)),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await _repository.delete(folder.id);
      await _load();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired) {
        await _returnToPin();
      }
    }
  }

  Future<void> _pickCover(GlassLockedFolder folder) async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    try {
      final ids = await _repository.assetIds(folder.id);
      final assets = await ref.read(driftProvider).timelineRepository.lockedAssetsByIds(user.id, ids);
      if (!mounted || assets.isEmpty) {
        return;
      }
      final picked = await showModalBottomSheet<BaseAsset>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: 320,
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: assets.length,
              itemBuilder: (_, index) => InkWell(
                onTap: () => Navigator.pop(sheetContext, assets[index]),
                child: Thumbnail.fromAsset(asset: assets[index], size: const Size(160, 160)),
              ),
            ),
          ),
        ),
      );
      if (picked == null) {
        return;
      }
      await _repository.setCover(folder.id, picked.remoteId ?? picked.id);
      await _load();
    } on LockedFolderRequestException catch (error) {
      if (error.failure == LockedFolderFailure.sessionExpired) {
        await _returnToPin();
      }
    }
  }

  Future<void> _open(GlassLockedFolder? folder) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LockedFolderContentsPage(folder: folder, onChanged: _load),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showOverlay) {
      return const SizedBox.expand(key: Key('locked-screen-cover'));
    }
    return PopScope(
      onPopInvokedWithResult: (didPop, _) => didPop ? ref.read(authProvider.notifier).lockPinCode() : null,
      child: _loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _unsupported
          ? const KeyedSubtree(key: Key('locked-legacy'), child: _LegacyLockedTimeline())
          : LockedFolderOverview(
              folders: _folders,
              unassignedCount: _unassignedCount,
              covers: _covers,
              onOpen: (folder) => unawaited(_open(folder)),
              onOpenUnassigned: () => unawaited(_open(null)),
              onCreate: () => unawaited(_create()),
              onRename: (folder) => unawaited(_rename(folder)),
              onDelete: (folder) => unawaited(_delete(folder)),
              onCover: (folder) => unawaited(_pickCover(folder)),
            ),
    );
  }
}

class _LegacyLockedTimeline extends ConsumerWidget {
  const _LegacyLockedTimeline();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProviderScope(
      overrides: [
        timelineServiceProvider.overrideWith((ref) {
          final user = ref.watch(currentUserProvider);
          if (user == null) {
            throw Exception('User must be logged in to access locked folder');
          }
          final timelineService = ref.watch(timelineFactoryProvider).lockedFolder(user.id);
          ref.onDispose(timelineService.dispose);
          return timelineService;
        }),
      ],
      child: Timeline(
        appBar: MesmerizingSliverAppBar(title: context.t.locked_folder),
        bottomSheet: const LockedFolderBottomSheet(),
      ),
    );
  }
}
