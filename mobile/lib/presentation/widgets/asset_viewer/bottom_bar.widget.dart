import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/presentation/actions/action.dart';
import 'package:immich_mobile/presentation/actions/delete.action.dart';
import 'package:immich_mobile/presentation/actions/edit_asset.action.dart';
import 'package:immich_mobile/presentation/actions/restore.action.dart';
import 'package:immich_mobile/presentation/actions/share.action.dart';
import 'package:immich_mobile/presentation/actions/upload.action.dart';
import 'package:immich_mobile/presentation/widgets/action_buttons/add_action_button.widget.dart';
import 'package:immich_mobile/presentation/widgets/asset_viewer/ocr_toggle_button.widget.dart';
import 'package:immich_mobile/providers/asset_viewer/asset_viewer.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/routes.provider.dart';
import 'package:immich_mobile/widgets/asset_viewer/video_controls.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';
import 'package:immich_mobile/widgets/glass/glass_surface.dart';
import 'package:immich_ui/immich_ui.dart';

// Resolved here rather than as an ActionColumnButton so a hidden restore
// takes no slot in the spaceEvenly row below.
List<Widget> _iconActions(BuildContext context, WidgetRef ref, List<ActionBuilder> actions) => actions
    .map((action) => action.create(context, ref))
    .nonNulls
    .map(
      (item) => IconButton(
        tooltip: item.label,
        onPressed: () => item.onAction(),
        onLongPress: item.onSecondaryAction == null ? null : () => item.onSecondaryAction!(),
        icon: Icon(item.icon),
        style: IconButton.styleFrom(minimumSize: const Size(48, 48), tapTargetSize: MaterialTapTargetSize.padded),
      ),
    )
    .toList(growable: false);

class ViewerBottomBar extends ConsumerWidget {
  const ViewerBottomBar({super.key, this.filmstrip});

  final Widget? filmstrip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asset = ref.watch(assetViewerProvider.select((s) => s.currentAsset));
    if (asset == null) {
      return const SizedBox.shrink();
    }

    final isReadonlyModeEnabled = ref.watch(readonlyModeProvider);
    final showingDetails = ref.watch(assetViewerProvider.select((s) => s.showingDetails));
    final isInLockedView = ref.watch(inLockedViewProvider);
    final isInTrash = ref.watch(timelineServiceProvider).origin == TimelineOrigin.trash;

    final originalTheme = context.themeData;

    final actions = <Widget>[
      ..._iconActions(context, ref, const [RestoreAction(source: .viewer), ShareAction(source: .viewer)]),

      if (!isInLockedView) ...[
        if (!isInTrash) ...[
          ..._iconActions(context, ref, const [
            UploadAction(source: .viewer, showProgress: true),
            EditAssetAction(source: .viewer),
          ]),
          if (asset.hasRemote) ImmichColorOverride(color: null, child: AddActionButton(originalTheme: originalTheme)),
        ],
        ..._iconActions(context, ref, const [DeleteAction(source: .viewer)]),
      ],
    ];

    return AnimatedSwitcher(
      duration: Durations.short4,
      child: Theme(
        data: context.themeData.copyWith(
          iconTheme: const IconThemeData(size: ImmichIconSize.md, color: Colors.white),
          textTheme: context.themeData.textTheme.copyWith(
            labelLarge: context.themeData.textTheme.labelLarge?.copyWith(color: Colors.white),
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black45, Colors.black12, Colors.transparent],
                      stops: [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!showingDetails && asset.isImage) OcrToggleButton(asset: asset),
                    if (!showingDetails && asset.isVideo) VideoControls(videoPlayerName: asset.id),
                    if (filmstrip != null) filmstrip!,
                    if (!isReadonlyModeEnabled)
                      GlassSurface(
                        radius: GlassTokens.of(context).pillRadius,
                        highlight: GlassHighlight.top,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: ImmichColorOverride(
                          color: Colors.white,
                          child: IconTheme(
                            data: const IconThemeData(size: 22, color: Colors.white),
                            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: actions),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
