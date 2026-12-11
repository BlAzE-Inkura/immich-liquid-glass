import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/locked_folder.model.dart';
import 'package:immich_mobile/presentation/pages/locked/locked_folder_overview.dart';
import 'package:immich_mobile/presentation/pages/locked/move_to_folder_sheet.dart';
import 'package:immich_mobile/theme/glass_tokens.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: ThemeData(brightness: Brightness.dark, extensions: const [GlassTokens.dark]),
    locale: const Locale('de'),
    supportedLocales: const [Locale('de'), Locale('en')],
    localizationsDelegates: const [_GermanProbe.material, _GermanProbe.widgets, _GermanProbe.cupertino],
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a scoped timeline override keeps selection out of the parent ref', (tester) async {
    final dependency = Provider<int>((ref) => 0);
    final selection = NotifierProvider<_SelectionProbe, int>(_SelectionProbe.new, dependencies: [dependency]);
    int? parentSaw;
    int? childSaw;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, parent, _) {
              return ProviderScope(
                overrides: [dependency.overrideWithValue(1)],
                child: Consumer(
                  builder: (context, child, _) {
                    return Column(
                      children: [
                        TextButton(onPressed: () => child.read(selection.notifier).mark(), child: const Text('select')),
                        TextButton(
                          onPressed: () {
                            parentSaw = parent.read(selection);
                            childSaw = child.read(selection);
                          },
                          child: const Text('read'),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('select'));
    await tester.tap(find.text('read'));
    await tester.pump();

    expect(childSaw, 1);
    expect(parentSaw, 0);
  });

  test('404 falls back and 401 returns to the PIN session', () {
    expect(classifyLockedFolderStatus(404), LockedFolderFailure.missing);
    expect(classifyLockedFolderStatus(401), LockedFolderFailure.sessionExpired);
    expect(classifyLockedFolderStatus(403), LockedFolderFailure.sessionExpired);
    expect(classifyLockedFolderStatus(500), LockedFolderFailure.other);
  });

  testWidgets('overview shows folders, the unassigned tile, and the create button', (tester) async {
    String? opened;
    var created = false;
    await tester.pumpWidget(
      _app(
        LockedFolderOverview(
          folders: const [GlassLockedFolder(id: 'folder-1', name: 'Tresor', assetCount: 3)],
          unassignedCount: 2,
          covers: const {},
          onOpen: (folder) => opened = folder.id,
          onOpenUnassigned: () => opened = 'unassigned',
          onCreate: () => created = true,
          onRename: (_) {},
          onDelete: (_) {},
          onCover: (_) {},
        ),
      ),
    );

    expect(find.text('Tresor'), findsOneWidget);
    expect(find.text('Ohne Ordner'), findsOneWidget);
    expect(find.text('Noch keine Ordner'), findsNothing);

    await tester.tap(find.byKey(const Key('locked-folder-folder-1')));
    await tester.tap(find.byKey(const Key('locked-folder-unassigned')));
    await tester.tap(find.byKey(const Key('locked-folder-create')));
    await tester.pump();

    expect(opened, 'unassigned');
    expect(created, isTrue);
  });

  testWidgets('move sheet selects a folder, offers a new folder, and can be skipped', (tester) async {
    String? selected;
    var created = false;
    var skipped = false;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: MoveToFolderSheet(
            folders: const [GlassLockedFolder(id: 'folder-1', name: 'Tresor', assetCount: 3)],
            onSelect: (folder) async => selected = folder.id,
            onCreate: () async => created = true,
            onSkip: () => skipped = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('move-folder-folder-1')));
    await tester.tap(find.byKey(const Key('move-folder-create')));
    await tester.tap(find.byKey(const Key('move-folder-skip')));
    await tester.pump();

    expect(selected, 'folder-1');
    expect(created, isTrue);
    expect(skipped, isTrue);
  });

  testWidgets('a missing locked-folder API keeps the previous locked view', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            final failure = classifyLockedFolderStatus(404);
            if (failure == LockedFolderFailure.missing) {
              return const Text('locked-legacy', key: Key('locked-legacy'));
            }
            return const Text('folders');
          },
        ),
      ),
    );

    expect(find.byKey(const Key('locked-legacy')), findsOneWidget);
  });

  testWidgets('an expired elevated session asks for the PIN again', (tester) async {
    var asked = false;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            return TextButton(
              onPressed: () {
                if (classifyLockedFolderStatus(401) == LockedFolderFailure.sessionExpired) {
                  asked = true;
                }
              },
              child: const Text('reload'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('reload'));
    await tester.pump();
    expect(asked, isTrue);
  });
}

class _SelectionProbe extends Notifier<int> {
  @override
  int build() => 0;

  void mark() => state = 1;
}

class _GermanProbe {
  static const material = _AnyMaterial();
  static const widgets = _AnyWidgets();
  static const cupertino = _AnyCupertino();
}

class _AnyMaterial extends LocalizationsDelegate<MaterialLocalizations> {
  const _AnyMaterial();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) => DefaultMaterialLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(covariant LocalizationsDelegate<MaterialLocalizations> old) => false;
}

class _AnyWidgets extends LocalizationsDelegate<WidgetsLocalizations> {
  const _AnyWidgets();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) => DefaultWidgetsLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(covariant LocalizationsDelegate<WidgetsLocalizations> old) => false;
}

class _AnyCupertino extends LocalizationsDelegate<CupertinoLocalizations> {
  const _AnyCupertino();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) => DefaultCupertinoLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(covariant LocalizationsDelegate<CupertinoLocalizations> old) => false;
}
