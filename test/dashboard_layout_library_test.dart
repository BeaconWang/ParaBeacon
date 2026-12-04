import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/data/dashboard_layout_library.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedLayout _sampleLayout({String title = 'Flight', int gridSize = 32}) {
  final altitude = ControlCatalog.byId('altitude')!;
  return SavedLayout(
    pages: [
      DashPage(
        id: 'page_0',
        title: title,
        controls: [
          PlacedControl(
            instanceId: 'ctrl_0',
            type: altitude,
            col: 1,
            row: 2,
            cols: 3,
            rows: 4,
          ),
        ],
      ),
      DashPage(id: 'page_1'),
    ],
    gridSize: gridSize.toDouble(),
    currentPage: 0,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('saves, renames, deletes and restores named layouts', () async {
    final library = DashboardLayoutLibrary.createForTest();
    await library.ensureLoaded();
    expect(library.layouts, isEmpty);

    final entry = await library.add(
      name: '  XC machine  ',
      layout: _sampleLayout(),
    );
    expect(entry, isNotNull);
    expect(entry!.name, 'XC machine');
    expect(entry.pageCount, 2);
    expect(DashboardLayoutLibrary.isValidId(entry.id), isTrue);

    expect(await library.rename(entry.id, 'Thermals'), isTrue);
    expect(library.layouts.single.name, 'Thermals');

    // A second instance must restore the persisted library.
    final restored = DashboardLayoutLibrary.createForTest();
    await restored.ensureLoaded();
    expect(restored.layouts, hasLength(1));
    expect(restored.layouts.single.name, 'Thermals');
    expect(restored.layouts.single.pageTitles, ['Flight', null]);

    expect(await library.delete(entry.id), isTrue);
    expect(library.layouts, isEmpty);
    expect(await library.rename(entry.id, 'Gone'), isFalse);
  });

  test('stored snapshots do not share controls with the live dashboard', () async {
    final library = DashboardLayoutLibrary.createForTest();
    final live = _sampleLayout();
    final entry = await library.add(name: 'Snapshot', layout: live);

    live.pages.first.controls.single.col = 9;
    live.pages.first.controls.single.settings['showTitle'] = false;

    final stored = library.byId(entry!.id)!;
    expect(stored.layout.pages.first.controls.single.col, 1);
    expect(stored.layout.pages.first.controls.single.settings['showTitle'], isNotNull);
  });

  test('rejects invalid names and honours the layout limit', () async {
    final library = DashboardLayoutLibrary.createForTest();
    await library.ensureLoaded();

    expect(
      () => library.add(name: '   ', layout: _sampleLayout()),
      throwsArgumentError,
    );
    expect(
      () => library.add(name: 'x' * 61, layout: _sampleLayout()),
      throwsArgumentError,
    );

    for (var index = 0; index < DashboardLayoutLibrary.maxLayouts; index++) {
      expect(
        await library.add(name: 'Layout $index', layout: _sampleLayout()),
        isNotNull,
      );
    }
    expect(library.isFull, isTrue);
    expect(
      await library.add(name: 'One too many', layout: _sampleLayout()),
      isNull,
    );
  });

  test('renames and clears page titles of a stored layout', () async {
    final library = DashboardLayoutLibrary.createForTest();
    final entry = await library.add(name: 'Pages', layout: _sampleLayout());
    expect(entry, isNotNull);

    expect(await library.renamePage(entry!.id, 0, 'Climb'), isTrue);
    expect(library.byId(entry.id)!.layout.pages.first.title, 'Climb');

    // A blank title clears it, so the page shows as untitled.
    expect(await library.renamePage(entry.id, 0, '   '), isTrue);
    expect(library.byId(entry.id)!.layout.pages.first.title, isNull);

    expect(await library.renamePage(entry.id, 5, 'Out of range'), isFalse);
    expect(
      () => library.renamePage(entry.id, 0, 'x' * 61),
      throwsArgumentError,
    );
  });

  test('selects upload pages without mutating the source layout', () async {
    final source = _sampleLayout();

    final subset = DashboardLayoutLibrary.selectPages(source, [1]);
    expect(subset, isNotNull);
    expect(subset!.pages, hasLength(1));
    expect(subset.pages.single.title, isNull);

    subset.pages.single.title = 'Changed';
    expect(source.pages[1].title, isNull);

    expect(DashboardLayoutLibrary.selectPages(source, const <int>[]), isNull);
  });

  test('records the remote id of an uploaded layout', () async {
    final library = DashboardLayoutLibrary.createForTest();
    final entry = await library.add(name: 'Cloud', layout: _sampleLayout());
    expect(entry!.remoteId, isNull);

    expect(await library.attachRemote(entry.id, 'layout_abc123'), isTrue);
    expect(library.byId(entry.id)!.remoteId, 'layout_abc123');

    final restored = DashboardLayoutLibrary.createForTest();
    await restored.ensureLoaded();
    expect(restored.layouts.single.remoteId, 'layout_abc123');
  });
}
