import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'l10n/app_localizations.dart';
import 'dashboard_menu_content.dart';

import 'controls/app_notice.dart';
import 'controls/accounts_sheet.dart';
import 'controls/about_sheet.dart';
import 'controls/aircraft_settings_sheet.dart';
import 'controls/airspace_alert_settings_sheet.dart';
import 'controls/airspace_editor_sheet.dart';
import 'controls/auto_flight_settings_sheet.dart';
import 'controls/live_tracking_settings_sheet.dart';
import 'controls/add_control_sheet.dart';
import 'controls/bluetooth_sensor_sheet.dart';
import 'controls/altimeter_qnh_settings_sheet.dart';
import 'controls/sheet_notice_host.dart';
import 'controls/control_catalog.dart';
import 'controls/control_context_menu.dart';
import 'controls/control_settings_sheet.dart';
import 'controls/control_widget.dart';
import 'controls/dashboard_layout_manager_sheet.dart';
import 'controls/competition_task_sheet.dart';
import 'controls/display_settings_sheet.dart';
import 'controls/desktop_scrolling.dart';
import 'controls/unit_settings_sheet.dart';
import 'controls/dash_page.dart';
import 'controls/placed_control.dart';
import 'controls/vario_sound_settings_sheet.dart';
import 'controls/view_mode_control.dart';
import 'controls/altitude_announcement_settings_sheet.dart';
import 'controls/other_settings_sheet.dart';
import 'controls/landing_points_sheet.dart';
import 'controls/map_picker_sheet.dart' show showMapPickerSheet;
import 'data/aircraft_settings.dart';
import 'data/airspace_alert_store.dart';
import 'data/airspace_editor_store.dart';
import 'data/dashboard_layout_remote_service.dart';
import 'data/dashboard_layout_template_source.dart';
import 'data/dashboard_page_templates.dart';
import 'data/live_tracking_settings.dart';
import 'data/parabeacon_account_service.dart';
import 'data/debug_settings.dart';
import 'data/flight_recorder.dart';
import 'data/flight_state.dart';
import 'data/sensors/internal_sensor_service.dart';
import 'data/sensors/barometer_source.dart';
import 'data/landing_point_store.dart';
import 'data/competition/competition_task_store.dart';
import 'data/layout_store.dart';
import 'data/recording_settings.dart';
import 'data/xcontest_auth_service.dart';
import 'theme/locale_controller.dart';
import 'theme/theme_controller.dart';
import 'theme/theme_settings_sheet.dart';
import 'theme/language_settings_sheet.dart';

class DashGridPage extends StatefulWidget {
  const DashGridPage({super.key, this.remoteService});

  /// Overrides the ParaBeacon Server layout service, for tests.
  final DashboardLayoutRemoteService? remoteService;

  @override
  State<DashGridPage> createState() => _DashGridPageState();
}

class _DashGridPageState extends State<DashGridPage> {
  DashboardLayoutRemoteService get _remote =>
      widget.remoteService ?? DashboardLayoutRemoteService.instance;

  double _gridSize = 32.0;
  bool _menuOpen = false;
  // Start in view mode on cold launch when the dashboard already has content:
  // pilots opening the app in flight should see their instrument dashboard,
  // not the edit affordances. If the dashboard is empty (first launch or
  // after "Clear all controls"), _loadLayout flips this to true so the user
  // lands directly in edit mode and can add their first control.
  bool _isEditMode = false;

  // "Page layout template" chooser data: the pages of the dashboard layout
  // selected on the ParaBeacon Server (or empty when none is available).
  List<PageLayoutTemplate>? _pageTemplates;
  String? _pageTemplateSourceName;
  bool _loadingPageTemplates = false;

  // Dashboard pages (tabs). The user swipes horizontally to switch pages in
  // view mode and can add pages in edit mode.
  final List<DashPage> _pages = [DashPage(id: 'page_0')];
  int _currentPage = 0;
  int _pageSeq = 1;
  late final PageController _pageController;

  bool _isInterfaceLocked = false;
  bool _unlockPageVisible = false;
  bool _unlockControlsVisible = false;
  double _unlockSliderProgress = 0.0;
  int _interfaceLockReturnPage = 0;
  Timer? _unlockScreenIdleTimer;
  static const Duration _unlockScreenIdleTimeout = Duration(seconds: 10);

  bool get _canLockInterface =>
      FlightState.instance.isFlying || FlightState.instance.autoDetect;

  bool get _isBlackLockScreen =>
      _isInterfaceLocked && _unlockPageVisible && !_unlockControlsVisible;

  // Auto-hide state for the bottom page indicator in view mode. The indicator
  // is revealed while the user is swiping between pages and then fades out
  // one second after the swipe settles, so it doesn't linger over the
  // dashboard content. In edit mode the indicator stays permanently visible
  // (the pilot needs it to customize page icons and delete pages).
  bool _pageIndicatorVisible = false;
  Timer? _pageIndicatorHideTimer;
  static const Duration _pageIndicatorHideDelay = Duration(seconds: 1);
  static const Duration _pageIndicatorFadeDuration = Duration(
    milliseconds: 200,
  );

  /// Controls on the currently visible page.
  List<PlacedControl> get _controls => _pages[_currentPage].controls;

  String? _selectedControlId;
  int _controlSeq = 0;

  // Stable per-control keys. Reusing the same GlobalKey for a given control
  // instance keeps its State alive when the widget tree around it changes
  // (e.g. selecting/deselecting swaps the edit-mode Stack for the view-mode
  // branch, and toggles an IgnorePointer wrapper). Without this, stateful
  // controls like the Map would be rebuilt from scratch on every
  // select/deselect and lose their zoom/pan.
  final Map<String, GlobalKey> _controlKeys = {};

  GlobalKey _keyFor(String instanceId) =>
      _controlKeys.putIfAbsent(instanceId, () => GlobalKey());

  // The single control on the current page that is currently "unlocked" and
  // therefore allowed to receive its own pointer events (map pan/zoom,
  // buttons, list scroll, etc.). Every other control on the page is treated
  // as a static, drawable-only display and swallows any pointer events except
  // the long-press that unlocks it. Reset when switching pages, tapping
  // empty background, or entering edit mode.
  String? _activeControlId;

  // Raw pointer tracking for the selected Vertical Graph. Pointer signals cover
  // mouse wheels and trackpads; the pointer map adds two-finger touch scrolling
  // without enabling interactions on any unselected control.
  final Map<int, Offset> _verticalGraphPointers = {};
  String? _verticalGraphGestureControlId;
  Offset? _verticalGraphTwoFingerCenter;
  double _verticalGraphTwoFingerRemainder = 0.0;

  // Accumulated pixel offset during a control drag (before grid snapping).
  Offset _dragAccum = Offset.zero;
  int _dragStartCol = 0;
  int _dragStartRow = 0;
  int _dragStartCols = 0;
  int _dragStartRows = 0;

  // Drag state
  double _dragOffset = 0.0;
  double _menuHeight = 300.0; // measured from the menu panel after layout
  final GlobalKey _menuKey = GlobalKey();

  /// Measures the actual rendered menu-panel height and updates [_menuHeight]
  /// so the pull-down offset matches the content (no blank space below items).
  void _measureMenu() {
    final ctx = _menuKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final h = box.size.height;
    if ((h - _menuHeight).abs() > 0.5) {
      setState(() => _menuHeight = h);
    }
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    FlightState.instance.addListener(_onFlightStateChanged);
    _loadLayout();
  }

  void _onFlightStateChanged() {
    if (mounted) setState(() {});
  }

  /// Restores the saved dashboard layout (pages, controls, grid size,
  /// last-viewed page) if any.
  Future<void> _loadLayout() async {
    final saved = await LayoutStore.instance.load();
    if (!mounted) return;
    if (saved != null) _applyLayout(saved);

    final allPagesEmpty = _pages.every((page) => page.controls.isEmpty);
    if (allPagesEmpty) {
      final loadOptimal = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final l10n = AppLocalizations.of(dialogContext);
          return AlertDialog(
            content: Text(l10n.blankInterfacePrompt),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.no),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.yes),
              ),
            ],
          );
        },
      );
      if (!mounted) return;
      if (loadOptimal == true) {
        await _loadOptimalTemplate();
        if (!mounted) return;
      }
    }

    // Keep a declined or ineligible empty dashboard usable in edit mode.
    final hasAnyControl = _pages.any((page) => page.controls.isNotEmpty);
    if (!hasAnyControl && !_isEditMode) {
      setState(() => _isEditMode = true);
    }
  }

  /// Replaces the live dashboard and resets transient state after an import or
  /// restore.
  ///
  /// With [fitToViewport], every page's controls are rescaled so the layout
  /// fills the current screen regardless of the resolution it was authored on.
  void _applyLayout(SavedLayout saved, {bool fitToViewport = false}) {
    _pageIndicatorHideTimer?.cancel();
    final List<DashPage> pages;
    if (fitToViewport) {
      final viewport = MediaQuery.sizeOf(context);
      var nextControlSeq = 0;
      pages = [
        for (final page in saved.pages)
          DashPage(
            id: page.id,
            icon: page.icon,
            title: page.title,
            controls: DashboardPageTemplates.rescaleControls(
              sourceControls: page.controls,
              viewport: viewport,
              gridSize: saved.gridSize,
              nextInstanceId: () => 'ctrl_${nextControlSeq++}',
            ),
          ),
      ];
    } else {
      pages = saved.pages;
    }
    setState(() {
      _pages
        ..clear()
        ..addAll(pages);
      _gridSize = saved.gridSize;
      _currentPage = saved.currentPage;
      _selectedControlId = null;
      _activeControlId = null;
      _controlKeys.clear();
      _pageIndicatorVisible = false;
      _verticalGraphPointers.clear();
      _verticalGraphGestureControlId = null;
      _verticalGraphTwoFingerCenter = null;
      _verticalGraphTwoFingerRemainder = 0.0;
      _isEditMode = !_pages.any((page) => page.controls.isNotEmpty);

      // Advance the id sequences past any restored ids so new pages/controls
      // never collide with loaded ones.
      _pageSeq = _pages.length;
      _controlSeq = 0;
      for (final page in _pages) {
        for (final control in page.controls) {
          final n = _seqFromId(control.instanceId, 'ctrl_');
          if (n != null && n >= _controlSeq) _controlSeq = n + 1;
        }
        final pageNumber = _seqFromId(page.id, 'page_');
        if (pageNumber != null && pageNumber >= _pageSeq) {
          _pageSeq = pageNumber + 1;
        }
      }
    });

    // Always sync: after importing, the PageView can still be on an index from
    // the previous layout even when the imported current page is zero.
    final pageIndex = _currentPage;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(pageIndex);
      }
    });
  }

  /// Extracts the numeric suffix of an id like `ctrl_12` / `page_3`.
  int? _seqFromId(String id, String prefix) {
    if (!id.startsWith(prefix)) return null;
    return int.tryParse(id.substring(prefix.length));
  }

  /// Persists the current layout (debounced).
  void _saveLayout() {
    LayoutStore.instance.save(
      pages: _pages,
      gridSize: _gridSize,
      currentPage: _currentPage,
    );
  }

  /// Opens the layout manager: layouts saved on this device plus the layouts
  /// stored on the ParaBeacon Server for the signed-in account.
  Future<void> _openDashboardLayoutManager() async {
    await showDashboardLayoutManagerSheet(
      context,
      currentLayout: () => SavedLayout(
        pages: List<DashPage>.from(_pages),
        gridSize: _gridSize,
        currentPage: _currentPage,
      ),
      onApplyLayout: (layout) async {
        if (!mounted) return;
        _applyLayout(layout, fitToViewport: true);
        await LayoutStore.instance.flush(
          pages: _pages,
          gridSize: _gridSize,
          currentPage: _currentPage,
        );
      },
      onApplyPage: _applyPageToCurrent,
      onRenameCurrentPage: _renamePage,
    );
    // The selected template source may have changed inside the sheet.
    if (mounted) unawaited(_ensurePageTemplates(refresh: true));
  }

  /// Renames a page of the live dashboard; a null [title] clears it.
  Future<void> _renamePage(int pageIndex, String? title) async {
    if (!mounted || pageIndex < 0 || pageIndex >= _pages.length) return;
    setState(() => _pages[pageIndex].title = title);
    // Titles are part of the layout, so persist them like any other edit.
    await LayoutStore.instance.flush(
      pages: _pages,
      gridSize: _gridSize,
      currentPage: _currentPage,
    );
  }

  /// Replaces the page being viewed with [pageIndex] from [layout], keeping the
  /// other pages (and the page's own id) untouched.
  Future<void> _applyPageToCurrent(SavedLayout layout, int pageIndex) async {
    if (!mounted ||
        pageIndex < 0 ||
        pageIndex >= layout.pages.length ||
        _pages.isEmpty) {
      return;
    }
    final source = layout.pages[pageIndex];
    // Controls get fresh instance ids and are rescaled to fill the current
    // page regardless of the source layout's resolution.
    final controls = DashboardPageTemplates.rescaleControls(
      sourceControls: source.controls,
      viewport: MediaQuery.sizeOf(context),
      gridSize: _gridSize,
      nextInstanceId: () => 'ctrl_${_controlSeq++}',
    );
    setState(() {
      final target = _pages[_currentPage];
      target
        ..title = source.title
        ..icon = source.icon
        ..controls.clear();
      target.controls.addAll(controls);
      _selectedControlId = null;
      _activeControlId = null;
      _controlKeys.clear();
      _verticalGraphPointers.clear();
      _verticalGraphGestureControlId = null;
    });
    await LayoutStore.instance.flush(
      pages: _pages,
      gridSize: _gridSize,
      currentPage: _currentPage,
    );
  }

  @override
  void dispose() {
    _pageIndicatorHideTimer?.cancel();
    _unlockScreenIdleTimer?.cancel();
    FlightState.instance.removeListener(_onFlightStateChanged);
    _pageController.dispose();
    super.dispose();
  }

  void _lockInterface() {
    if (_isInterfaceLocked || !_canLockInterface) return;
    _unlockScreenIdleTimer?.cancel();
    final dashboardPageIndex = _currentPage;
    setState(() {
      _isInterfaceLocked = true;
      _unlockPageVisible = false;
      _unlockControlsVisible = false;
      _unlockSliderProgress = 0.0;
      _interfaceLockReturnPage = _pages.length - 1;
      _isEditMode = false;
      _menuOpen = false;
      _dragOffset = 0;
      _selectedControlId = null;
      _activeControlId = null;
      _pageIndicatorHideTimer?.cancel();
      _pageIndicatorVisible = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isInterfaceLocked && _pageController.hasClients) {
        _pageController.jumpToPage(dashboardPageIndex + 1);
      }
    });
  }

  void _onDashboardPageChanged(int index) {
    if (_isInterfaceLocked && index == 0) {
      if (!_unlockPageVisible) {
        setState(() {
          _unlockPageVisible = true;
          _unlockControlsVisible = true;
          _unlockSliderProgress = 0.0;
        });
        _startUnlockScreenIdleTimer();
      }
      return;
    }
    final dashboardPageIndex = index - (_isInterfaceLocked ? 1 : 0);
    if (dashboardPageIndex < 0 || dashboardPageIndex >= _pages.length) return;

    _unlockScreenIdleTimer?.cancel();
    setState(() {
      _unlockPageVisible = false;
      _unlockControlsVisible = false;
      _unlockSliderProgress = 0.0;
      _currentPage = dashboardPageIndex;
      _selectedControlId = null;
      _activeControlId = null;
    });
    _saveLayout();
  }

  void _startUnlockScreenIdleTimer() {
    _unlockScreenIdleTimer?.cancel();
    _unlockScreenIdleTimer = Timer(_unlockScreenIdleTimeout, () {
      if (!mounted || !_isInterfaceLocked || !_unlockPageVisible) return;
      setState(() {
        _unlockControlsVisible = false;
        _unlockSliderProgress = 0.0;
      });
    });
  }

  void _revealUnlockScreen() {
    if (!_isInterfaceLocked || !_unlockPageVisible) return;
    setState(() {
      _unlockControlsVisible = true;
      _unlockSliderProgress = 0.0;
    });
    _startUnlockScreenIdleTimer();
  }

  void _updateUnlockSlider(DragUpdateDetails details, double maxTravel) {
    if (!_isInterfaceLocked || !_unlockPageVisible || !_unlockControlsVisible) {
      return;
    }
    if (maxTravel <= 0) return;
    setState(() {
      _unlockSliderProgress =
          (_unlockSliderProgress + details.delta.dx / maxTravel)
              .clamp(0.0, 1.0)
              .toDouble();
    });
  }

  void _finishUnlockSlider() {
    if (_unlockSliderProgress >= 0.85) {
      _unlockInterface();
      return;
    }
    setState(() => _unlockSliderProgress = 0.0);
  }

  void _unlockInterface() {
    _unlockScreenIdleTimer?.cancel();
    final targetPage = _interfaceLockReturnPage
        .clamp(0, _pages.length - 1)
        .toInt();
    setState(() {
      _isInterfaceLocked = false;
      _unlockPageVisible = false;
      _unlockControlsVisible = false;
      _unlockSliderProgress = 0.0;
      _currentPage = targetPage;
    });
    _saveLayout();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(targetPage);
      }
    });
  }

  /// Reveals the bottom page indicator and (re)arms the auto-hide timer so it
  /// fades out [_pageIndicatorHideDelay] after the last page-swipe activity.
  /// No-op in edit mode, where the indicator is always visible.
  void _revealPageIndicator() {
    if (_isEditMode) return;
    _pageIndicatorHideTimer?.cancel();
    if (!_pageIndicatorVisible) {
      setState(() => _pageIndicatorVisible = true);
    }
  }

  /// Starts (or restarts) the countdown that hides the page indicator after
  /// a swipe finishes. Called on scroll-end so cross-page flings that emit
  /// multiple end events collapse into a single 1s hide delay.
  void _schedulePageIndicatorHide() {
    if (_isEditMode) return;
    _pageIndicatorHideTimer?.cancel();
    _pageIndicatorHideTimer = Timer(_pageIndicatorHideDelay, () {
      if (!mounted) return;
      if (_isEditMode) return;
      if (!_pageIndicatorVisible) return;
      setState(() => _pageIndicatorVisible = false);
    });
  }

  void _openMenu() {
    if (_isInterfaceLocked) return;
    setState(() {
      _menuOpen = true;
      _dragOffset = _menuHeight;
    });
  }

  void _closeMenu() {
    setState(() {
      _menuOpen = false;
      _dragOffset = 0.0;
    });
  }

  void _onDragStart(DragStartDetails details) {
    _dragOffset = 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dy).clamp(0.0, _menuHeight);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    // Open the top menu when either:
    // 1) pull-down distance exceeds 30% of the current window height, OR
    // 2) the menu has been fully pulled into view.
    //
    // This keeps the gesture responsive on tall screens while still allowing
    // short menus to open as soon as they are fully revealed.
    final windowHeight = MediaQuery.of(context).size.height;
    final byWindowThreshold = _dragOffset > windowHeight * 0.30;
    final byFullMenuReveal = _dragOffset >= _menuHeight;

    if (byWindowThreshold || byFullMenuReveal) {
      _openMenu();
    } else {
      _closeMenu();
    }
  }

  // --- Drag-to-close (dragging up on the open menu) ---

  void _onCloseDragStart(DragStartDetails details) {
    // Start tracking from the fully-open position.
    _menuOpen = false;
    _dragOffset = _menuHeight;
    setState(() {});
  }

  void _onCloseDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dy).clamp(0.0, _menuHeight);
    });
  }

  void _onCloseDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    // Close on a clear upward fling, or when dragged past the halfway point up.
    if (velocity < -300 || _dragOffset < _menuHeight * 0.6) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  double get _effectiveMenuOffset => _menuOpen ? _menuHeight : _dragOffset;

  /// Handles a tap on a menu item.
  Future<void> _onMenuAction(String action) async {
    switch (action) {
      case 'add_control':
        _closeMenu();
        await _addControlFromMenu();
        break;
      case 'add_page':
        _closeMenu();
        _addPage();
        break;
      case 'toggle_edit':
        setState(() {
          _isEditMode = !_isEditMode;
          if (!_isEditMode) _selectedControlId = null;
          // Edit-mode transitions always re-lock controls: entering edit
          // mode means the user is arranging widgets (not interacting with
          // them); leaving it returns to a clean, fully-locked dashboard.
          _activeControlId = null;
          // Edit mode pins the page indicator on-screen (needed to reorder
          // icons and delete pages); leaving edit mode hands control back
          // to the swipe-driven auto-hide. Cancel any pending hide timer
          // and reset the visible flag so view mode starts hidden until
          // the user swipes again.
          _pageIndicatorHideTimer?.cancel();
          _pageIndicatorVisible = false;
        });
        break;
      case 'preferences':
        _closeMenu();
        await _openPreferences();
        break;
      case 'layout_manager':
        _closeMenu();
        await _openDashboardLayoutManager();
        break;
      case 'lock_interface':
        _closeMenu();
        _lockInterface();
        break;
    }
  }

  /// Adds a new empty page after the current one and navigates to it.
  void _addPage() {
    setState(() {
      final newPage = DashPage(id: 'page_${_pageSeq++}');
      final insertAt = _currentPage + 1;
      _pages.insert(insertAt, newPage);
      _currentPage = insertAt;
      _selectedControlId = null;
      _isEditMode = true;
    });
    _saveLayout();
    // Jump the PageView to the new page after the frame so it exists.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_currentPage);
      }
    });
  }

  /// Deletes the current page (keeping at least one page).
  void _deleteCurrentPage() {
    if (_pages.length <= 1) return;
    setState(() {
      _pages.removeAt(_currentPage);
      if (_currentPage >= _pages.length) {
        _currentPage = _pages.length - 1;
      }
      _selectedControlId = null;
      _activeControlId = null;
    });
    _saveLayout();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_currentPage);
      }
    });
  }

  /// Opens the app preferences sheet (full screen).
  Future<void> _openPreferences() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // Background driven by the theme's bottomSheetTheme so runtime theme
      // switches (via the Theme picker inside this sheet) repaint every
      // pixel live — capturing `Theme.of(context)…` here would freeze the
      // sheet chrome on the old palette.
      // Full-screen: no rounded corners, occupies the entire available height.
      shape: const RoundedRectangleBorder(),
      constraints: const BoxConstraints.expand(),
      builder: (context) {
        // Local state within the sheet, applied back via the parent setState.
        return SheetNoticeHost(
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              final theme = Theme.of(context);
              final l10n = AppLocalizations.of(context);
              Widget sectionHeading(String title) => Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(title, style: theme.textTheme.titleMedium),
              );
              return SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pinned header with a close button.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(
                        children: [
                          Icon(
                            Icons.settings_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.preferences,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            tooltip: l10n.close,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    // Scrollable settings content fills the rest of the screen.
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        children: [
                          sectionHeading(l10n.preferencesSectionAccountFlight),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.account_circle_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.accounts),
                            subtitle: Text(l10n.accountsSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showAccountsSheet(context);
                              setSheetState(() {});
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.flight,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.aircraft),
                            subtitle: Text(
                              AircraftSettings.instance.manufacturer
                                          .trim()
                                          .isEmpty &&
                                      AircraftSettings.instance.model
                                          .trim()
                                          .isEmpty
                                  ? l10n.aircraftSubtitle
                                  : AircraftSettings.instance.displayName,
                            ),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showAircraftSettingsSheet(context);
                              setSheetState(() {});
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.flight_takeoff,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.flightAutoSettingsTitle),
                            subtitle: Text(l10n.flightAutoSettingsSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showAutoFlightSettingsSheet(context);
                              setSheetState(() {});
                            },
                          ),
                          AnimatedBuilder(
                            animation: Listenable.merge([
                              XContestAuthService.instance,
                              ParaBeaconAccountService.instance,
                              LiveTrackingSettings.instance,
                            ]),
                            builder: (context, _) {
                              final auth = XContestAuthService.instance;
                              final paraBeacon =
                                  ParaBeaconAccountService.instance;
                              final trackingSettings =
                                  LiveTrackingSettings.instance;
                              final hasSelectedDestination =
                                  (auth.isSignedIn &&
                                      trackingSettings.xcontestEnabled) ||
                                  (paraBeacon.isSignedIn &&
                                      trackingSettings.parabeaconEnabled);
                              if (!auth.isSignedIn && !paraBeacon.isSignedIn) {
                                return const SizedBox.shrink();
                              }
                              return Column(
                                children: [
                                  const Divider(height: 1),
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      Icons.track_changes,
                                      color: theme.colorScheme.primary,
                                    ),
                                    title: Text(l10n.liveTracking),
                                    subtitle: Text(
                                      trackingSettings.temporaryDontShare
                                          ? l10n.liveTrackingTemporarilyDisabled
                                          : hasSelectedDestination
                                          ? l10n.liveTrackingReady
                                          : l10n.liveTrackingSubtitle,
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                    ),
                                    onTap: () async {
                                      await showLiveTrackingSettingsSheet(
                                        context,
                                      );
                                      setSheetState(() {});
                                    },
                                  ),
                                  const Divider(height: 1),
                                ],
                              );
                            },
                          ),
                          sectionHeading(l10n.preferencesSectionMapDisplay),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.place_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.landingPointsTitle),
                            subtitle: Text(
                              LandingPointStore.instance.defaultPoint?.name ??
                                  l10n.landingPointsSubtitle,
                            ),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showLandingPointsSheet(context);
                              setSheetState(() {});
                            },
                          ),
                          const Divider(height: 1),
                          AnimatedBuilder(
                            animation: CompetitionTaskStore.instance,
                            builder: (context, _) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.flag,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(l10n.competitionTaskTitle),
                              subtitle: Text(
                                CompetitionTaskStore.instance.hasTask
                                    ? l10n.competitionTaskSummarySubtitle(
                                        CompetitionTaskStore
                                            .instance
                                            .task!
                                            .turnpoints
                                            .length,
                                      )
                                    : l10n.competitionTaskSubtitle,
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                size: 20,
                              ),
                              onTap: () async {
                                await showCompetitionTaskSheet(context);
                                setSheetState(() {});
                              },
                            ),
                          ),
                          const Divider(height: 1),
                          AnimatedBuilder(
                            animation: AirspaceEditorStore.instance,
                            builder: (context, _) {
                              final airspaceStore =
                                  AirspaceEditorStore.instance;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.gpp_maybe_outlined,
                                  color: theme.colorScheme.primary,
                                ),
                                title: Text(l10n.airspaceEditor),
                                subtitle: Text(
                                  airspaceStore.entries.isEmpty
                                      ? l10n.airspaceEditorSubtitle
                                      : l10n.airspaceEditorSummary(
                                          airspaceStore.entries.length,
                                          airspaceStore.activeCount,
                                        ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right,
                                  size: 20,
                                ),
                                onTap: () async {
                                  await showAirspaceEditorSheet(context);
                                  setSheetState(() {});
                                },
                              );
                            },
                          ),
                          const Divider(height: 1),
                          // Airspace proximity/intrusion alerts: thresholds,
                          // alarm behaviour and the "silenced airspaces" list
                          // (snoozes and dismiss-for-today), all reachable
                          // without waiting for an alert to appear.
                          AnimatedBuilder(
                            animation: AirspaceAlertStore.instance,
                            builder: (context, _) {
                              final store = AirspaceAlertStore.instance;
                              final silenced = store.silencedAirspaces().length;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.shield_outlined,
                                  color: theme.colorScheme.primary,
                                ),
                                title: Text(l10n.airspaceAlertSettingsTitle),
                                subtitle: Text(
                                  silenced > 0
                                      ? l10n.airspaceAlertSilencedHint(silenced)
                                      : l10n.airspaceAlertSettingsEnabledSubtitle,
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right,
                                  size: 20,
                                ),
                                onTap: () async {
                                  await showAirspaceAlertSettingsSheet(context);
                                  setSheetState(() {});
                                },
                              );
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.straighten,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.units),
                            subtitle: Text(l10n.unitsSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () => showUnitSettingsSheet(context),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.display_settings_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.displaySettings),
                            subtitle: Text(l10n.displaySettingsSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () => showDisplaySettingsSheet(context),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.palette_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.theme),
                            subtitle: Text(
                              ThemeController.instance.current.labelOf(l10n),
                            ),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showThemeSettingsSheet(context);
                              // Refresh the subtitle in the still-open Preferences
                              // sheet so it reflects the newly-selected theme.
                              setSheetState(() {});
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.language,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.language),
                            subtitle: Text(
                              LocaleController.instance.current.labelOf(l10n),
                            ),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showLanguageSettingsSheet(context);
                              // Refresh the subtitle in the still-open Preferences
                              // sheet so it reflects the newly-selected language.
                              setSheetState(() {});
                            },
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.more_horiz,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.otherSettings),
                            subtitle: Text(l10n.otherSettingsSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await showOtherSettingsSheet(context);
                              setSheetState(() {});
                            },
                          ),
                          const Divider(height: 1),
                          sectionHeading(
                            l10n.preferencesSectionSensorsRecording,
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.bluetooth,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.bluetoothSensor),
                            subtitle: Text(l10n.bluetoothSensorSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () => showBluetoothSensorSheet(context),
                          ),
                          const Divider(height: 1),
                          AnimatedBuilder(
                            animation: BarometerSource.listenable,
                            builder: (context, _) {
                              if (!BarometerSource.isAvailable) {
                                return const SizedBox.shrink();
                              }
                              return Column(
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      Icons.speed,
                                      color: theme.colorScheme.primary,
                                    ),
                                    title: Text(l10n.altimeterQnhSettings),
                                    subtitle: Text(
                                      l10n.altimeterQnhSettingsSubtitle(
                                        InternalSensorService
                                            .instance
                                            .referencePressureHpa
                                            .toStringAsFixed(2),
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                    ),
                                    onTap: () async {
                                      await showAltimeterQnhSettingsSheet(
                                        context,
                                      );
                                      setSheetState(() {});
                                    },
                                  ),
                                  const Divider(height: 1),
                                ],
                              );
                            },
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.timeline,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.trackRecording),
                            subtitle: Text(
                              l10n.trackRecordingSubtitle(
                                RecordingSettings.instance.intervalMode ==
                                        RecordingIntervalMode.fixed1s
                                    ? l10n.recordingIntervalEvery1s
                                    : l10n.recordingIntervalSmart,
                                RecordingSettings.instance.detail ==
                                        RecordingDetail.full
                                    ? l10n.recordingDetailFull
                                    : l10n.recordingDetailXcTrack,
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () async {
                              await _showRecordingSettingsSheet(context);
                              setSheetState(() {});
                            },
                          ),
                          const Divider(height: 1),
                          sectionHeading(l10n.preferencesSectionAudio),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.graphic_eq,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.varioSoundSettings),
                            subtitle: Text(l10n.varioSoundSettingsSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () => showVarioSoundSettingsSheet(context),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.record_voice_over,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.altitudeAnnouncementTitle),
                            subtitle: Text(l10n.altitudeAnnouncementSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () =>
                                showAltitudeAnnouncementSettingsSheet(context),
                          ),
                          // Debug tools are only compiled/shown in debug builds.
                          if (kDebugMode) ...[
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 12,
                                bottom: 4,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.bug_report_outlined,
                                    color: theme.colorScheme.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    l10n.debug,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ],
                              ),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: Icon(
                                Icons.sensors,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(l10n.simulatedFlightData),
                              subtitle: Text(l10n.simulatedFlightDataSubtitle),
                              value: DebugSettings.instance.simulatorEnabled,
                              onChanged: (on) {
                                DebugSettings.instance.setSimulatorEnabled(on);
                                setSheetState(() {});
                              },
                            ),
                            if (DebugSettings.instance.simulatorEnabled)
                              const _SimStartLocationFields(),
                            if (DebugSettings.instance.simulatorEnabled)
                              Builder(
                                builder: (context) {
                                  final hasTask =
                                      CompetitionTaskStore.instance.hasTask;
                                  return SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    secondary: Icon(
                                      Icons.route_outlined,
                                      color: theme.colorScheme.primary,
                                    ),
                                    title: Text(l10n.simFollowTaskRoute),
                                    subtitle: Text(
                                      hasTask
                                          ? l10n.simFollowTaskRouteSubtitle
                                          : l10n.simFollowTaskRouteNoTask,
                                    ),
                                    value: DebugSettings
                                        .instance
                                        .simulateTaskRoute,
                                    onChanged: hasTask
                                        ? (on) {
                                            DebugSettings.instance
                                                .setSimulateTaskRoute(on);
                                            setSheetState(() {});
                                          }
                                        : null,
                                  );
                                },
                              ),
                          ],
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.info_outline,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(l10n.about),
                            subtitle: Text(l10n.aboutSubtitle),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap: () => showAboutSheet(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  /// Lets the user choose how flight track points are recorded: the smart
  /// interval (current logic, default) or a fixed 1-second interval.
  Future<void> _showRecordingSettingsSheet(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final settings = RecordingSettings.instance;
            final mode = settings.intervalMode;
            String thresholdLabel(int seconds) {
              switch (seconds) {
                case 30:
                  return l10n.shortFlightThreshold30Seconds;
                case 120:
                  return l10n.shortFlightThreshold2Minutes;
                case 300:
                  return l10n.shortFlightThreshold5Minutes;
                case 60:
                default:
                  return l10n.shortFlightThreshold1Minute;
              }
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.timeline,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            l10n.trackRecording,
                            style: theme.textTheme.titleLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.trackRecordingChooseHint,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      RadioListTile<RecordingIntervalMode>(
                        contentPadding: EdgeInsets.zero,
                        value: RecordingIntervalMode.smart,
                        groupValue: mode,
                        title: Text(l10n.trackRecordingSmart),
                        subtitle: Text(l10n.trackRecordingSmartSubtitle),
                        onChanged: (v) {
                          if (v == null) return;
                          RecordingSettings.instance.setIntervalMode(v);
                          setSheetState(() {});
                        },
                      ),
                      RadioListTile<RecordingIntervalMode>(
                        contentPadding: EdgeInsets.zero,
                        value: RecordingIntervalMode.fixed1s,
                        groupValue: mode,
                        title: Text(l10n.trackRecordingEverySecond),
                        subtitle: Text(l10n.trackRecordingEverySecondSubtitle),
                        onChanged: (v) {
                          if (v == null) return;
                          RecordingSettings.instance.setIntervalMode(v);
                          setSheetState(() {});
                        },
                      ),
                      const Divider(height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          Icons.dataset_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(l10n.recordMoreInformation),
                        subtitle: Text(
                          RecordingSettings.instance.detail ==
                                  RecordingDetail.full
                              ? l10n.recordMoreInformationFull
                              : l10n.recordMoreInformationXcTrack,
                        ),
                        value:
                            RecordingSettings.instance.detail ==
                            RecordingDetail.full,
                        onChanged: (on) {
                          RecordingSettings.instance.setDetail(
                            on ? RecordingDetail.full : RecordingDetail.xctrack,
                          );
                          setSheetState(() {});
                        },
                      ),
                      const Divider(height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          Icons.delete_sweep_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(l10n.autoDeleteShortFlights),
                        subtitle: Text(l10n.autoDeleteShortFlightsSubtitle),
                        value: settings.autoDeleteShortFlights,
                        onChanged: (enabled) async {
                          settings.setAutoDeleteShortFlights(enabled);
                          setSheetState(() {});
                          if (!enabled) return;
                          final seconds = settings.shortFlightThresholdSeconds;
                          await _promptDeleteExistingShortFlights(
                            context,
                            threshold: Duration(seconds: seconds),
                            durationLabel: thresholdLabel(seconds),
                          );
                        },
                      ),
                      if (settings.autoDeleteShortFlights)
                        Padding(
                          padding: const EdgeInsets.only(left: 56, right: 8),
                          child: DropdownButtonFormField<int>(
                            initialValue: settings.shortFlightThresholdSeconds,
                            decoration: InputDecoration(
                              labelText: l10n.shortFlightThreshold,
                            ),
                            items: [
                              for (final seconds
                                  in RecordingSettings
                                      .shortFlightThresholdOptions)
                                DropdownMenuItem<int>(
                                  value: seconds,
                                  child: Text(thresholdLabel(seconds)),
                                ),
                            ],
                            onChanged: (seconds) {
                              if (seconds == null) return;
                              settings.setShortFlightThresholdSeconds(seconds);
                              setSheetState(() {});
                            },
                          ),
                        ),
                      const Divider(height: 24),
                      // A phone that dies mid-flight used to take the whole
                      // recording with it; this guards the last few percent.
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          Icons.battery_alert_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(l10n.lowBatteryProtection),
                        subtitle: Text(l10n.lowBatteryProtectionSubtitle),
                        value: settings.lowBatteryProtection,
                        onChanged: (enabled) {
                          settings.setLowBatteryProtection(enabled);
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Counts logged flights shorter than [threshold] and, if any exist, asks
  /// the user whether to delete them. New short records are discarded
  /// silently by the recorder; this prompt only covers pre-existing ones.
  Future<void> _promptDeleteExistingShortFlights(
    BuildContext context, {
    required Duration threshold,
    required String durationLabel,
  }) async {
    final recorder = FlightRecorder.instance;
    final matches = recorder.tracksShorterThan(threshold);
    if (matches.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_outlined),
        title: Text(l10n.deleteExistingShortFlightsTitle),
        content: Text(
          l10n.deleteExistingShortFlightsMessage(matches.length, durationLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.keep),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) recorder.deleteTracks(matches);
  }

  /// Confirms with the user, then removes every control from the current
  /// dashboard. Wired to the edit-mode "Clear all controls" menu item.
  Future<void> _clearAllControls() async {
    if (_controls.isEmpty) return;
    final confirmed = await _confirmClearAll(context);
    if (confirmed != true) return;
    if (!mounted) return;
    setState(() {
      _controls.clear();
      _selectedControlId = null;
      _activeControlId = null;
    });
    _saveLayout();
  }

  Future<bool?> _confirmClearAll(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.clearAllControlsTitle),
        content: Text(l10n.clearAllControlsMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.clear),
          ),
        ],
      ),
    );
  }

  Future<void> _loadOptimalTemplate() async {
    final l10n = AppLocalizations.of(context);
    final SavedLayout? layout;
    RemoteDashboardLayout? best;
    try {
      final layouts = await _remote.list(allUsers: true);
      if (!mounted) return;
      best = DashboardLayoutTemplateSource.mostLiked(layouts);
      if (best == null) {
        AppNotice.show(l10n.dashboardLayoutRemoteEmpty);
        return;
      }
      layout = await _remote.download(
        best.id,
        owner: best.owner.isEmpty ? null : best.owner,
      );
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutLoadFailed);
      return;
    }
    final appliedTemplate = best;
    if (!mounted || layout == null || appliedTemplate == null) return;
    _applyLayout(layout, fitToViewport: true);
    await LayoutStore.instance.flush(
      pages: _pages,
      gridSize: _gridSize,
      currentPage: _currentPage,
    );
    try {
      await _remote.incrementApply(
        appliedTemplate.id,
        owner: appliedTemplate.owner.isEmpty ? null : appliedTemplate.owner,
      );
    } on Exception {
      // Best-effort: the layout is already applied locally.
    }
  }

  /// Loads the templates offered under "Page layout template": the pages of
  /// the dashboard layout selected on the ParaBeacon Server, or an empty list
  /// when nothing is selected or the download fails.
  Future<void> _ensurePageTemplates({bool refresh = false}) async {
    if (_loadingPageTemplates) return;
    if (!refresh && _pageTemplates != null) return;
    final l10n = AppLocalizations.of(context);
    final source = DashboardLayoutTemplateSource.instance;
    await source.ensureLoaded();
    if (!mounted) return;
    var selection = source.selection;
    if (selection == null) {
      // No layout picked yet: default to the most liked one published on the
      // server, mirroring the default in "Dashboard layouts".
      setState(() => _loadingPageTemplates = true);
      try {
        final layouts = await _remote.list(allUsers: true);
        if (!mounted) return;
        await source.selectMostLiked(layouts);
        selection = source.selection;
      } on Exception {
        // Offline: keep the chooser empty below.
      }
    }
    if (!mounted) return;
    if (selection == null) {
      setState(() {
        _pageTemplates = const <PageLayoutTemplate>[];
        _pageTemplateSourceName = null;
        _loadingPageTemplates = false;
      });
      return;
    }
    setState(() => _loadingPageTemplates = true);
    try {
      final layout = await source.loadSelectedLayout(refresh: refresh);
      if (!mounted) return;
      setState(() {
        _pageTemplates = layout == null
            ? const <PageLayoutTemplate>[]
            : DashboardPageTemplates.fromLayout(
                layout: layout,
                layoutName: selection!.name,
                l10n: l10n,
              );
        _pageTemplateSourceName = layout == null ? null : selection!.name;
      });
    } on Exception {
      if (!mounted) return;
      // Offline or the layout was removed: keep the chooser usable.
      setState(() {
        _pageTemplates = const <PageLayoutTemplate>[];
        _pageTemplateSourceName = null;
      });
    } finally {
      if (mounted) setState(() => _loadingPageTemplates = false);
    }
  }

  Future<void> _applyPageTemplate(PageLayoutTemplate template) async {
    final targetPage = _pages[_currentPage];
    if (targetPage.controls.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final l10n = AppLocalizations.of(dialogContext);
          return AlertDialog(
            title: Text(l10n.pageTemplateReplaceTitle),
            content: Text(l10n.pageTemplateReplaceMessage(template.title)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.pageTemplateReplace),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !mounted) return;
    }
    if (!_pages.contains(targetPage)) return;

    final controls = DashboardPageTemplates.createControlsFor(
      template: template,
      viewport: MediaQuery.of(context).size,
      gridSize: _gridSize,
      nextInstanceId: () => 'ctrl_${_controlSeq++}',
    );
    setState(() {
      targetPage.controls
        ..clear()
        ..addAll(controls);
      _selectedControlId = null;
      _activeControlId = null;
      _controlKeys.clear();
      _verticalGraphPointers.clear();
      _verticalGraphGestureControlId = null;
      _verticalGraphTwoFingerCenter = null;
      _verticalGraphTwoFingerRemainder = 0.0;
      _isEditMode = true;
    });
    _saveLayout();
  }

  /// Opens the control chooser and, on selection, places the new control on
  /// the grid at the first free spot.
  Future<void> _addControlFromMenu() async {
    final controlCounts = <String, int>{};
    for (final control in _controls) {
      controlCounts.update(
        control.type.id,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final ControlType? type = await showAddControlSheet(
      context,
      controlCounts: controlCounts,
    );
    if (type == null || !mounted) return;

    final position = _findFreeCell(type.defaultCols, type.defaultRows);
    setState(() {
      final control = PlacedControl.fromType(
        type,
        instanceId: 'ctrl_${_controlSeq++}',
        col: position.$1,
        row: position.$2,
      );
      _controls.add(control);
      _selectedControlId = control.instanceId;
      // Adding a control implies we want to see/edit it.
      _isEditMode = true;
    });
    _saveLayout();
  }

  /// Number of grid columns/rows that best matches the user's desired cell
  /// size ([_gridSize]) for the given [size]. Rounded (not floored) so the
  /// whole screen is used and the cell size stays closest to the target.
  int _gridCols(Size size) => (size.width / _gridSize).round().clamp(1, 1000);
  int _gridRows(Size size) => (size.height / _gridSize).round().clamp(1, 1000);

  /// Effective cell dimensions that divide *evenly* into the full screen:
  /// `cols * cellWidth == width` and `rows * cellHeight == height` exactly,
  /// regardless of the grid dimensions. Cells may be slightly non-square, but
  /// they tile the screen with no leftover gap at the right/bottom edges.
  double _cellWidth(Size size) => size.width / _gridCols(size);
  double _cellHeight(Size size) => size.height / _gridRows(size);

  /// Finds a grid cell (col, row) where a control of the given size does not
  /// overlap an existing one. Falls back to (0, 0) if the grid is full.
  (int, int) _findFreeCell(int cols, int rows) {
    final size = MediaQuery.of(context).size;
    final maxCols = _gridCols(size);
    final maxRows = _gridRows(size);

    for (int row = 0; row + rows <= maxRows; row++) {
      for (int col = 0; col + cols <= maxCols; col++) {
        if (!_overlapsExisting(col, row, cols, rows)) {
          return (col, row);
        }
      }
    }
    return (0, 0);
  }

  bool _overlapsExisting(int col, int row, int cols, int rows) {
    for (final c in _controls) {
      final overlapX = col < c.col + c.cols && col + cols > c.col;
      final overlapY = row < c.row + c.rows && row + rows > c.row;
      if (overlapX && overlapY) return true;
    }
    return false;
  }

  void _deleteControl(String instanceId) {
    setState(() {
      _controls.removeWhere((c) => c.instanceId == instanceId);
      if (_selectedControlId == instanceId) _selectedControlId = null;
      if (_activeControlId == instanceId) _activeControlId = null;
      _controlKeys.remove(instanceId);
    });
    _saveLayout();
  }

  /// Shows the long-press context menu for [control] and performs the action.
  Future<void> _showControlMenu(PlacedControl control) async {
    setState(() => _selectedControlId = control.instanceId);
    final action = await showControlContextMenu(context, control: control);
    if (action == null || !mounted) return;

    switch (action) {
      case ControlAction.settings:
        await showControlSettingsSheet(
          context,
          control: control,
          onChanged: () {
            setState(() {});
            _saveLayout();
          },
        );
        break;
      case ControlAction.duplicate:
        _duplicateControl(control);
        break;
      case ControlAction.bringToFront:
        setState(() {
          _controls.remove(control);
          _controls.add(control);
        });
        _saveLayout();
        break;
      case ControlAction.sendToBack:
        setState(() {
          _controls.remove(control);
          _controls.insert(0, control);
        });
        _saveLayout();
        break;
      case ControlAction.delete:
        _deleteControl(control.instanceId);
        break;
    }
  }

  void _duplicateControl(PlacedControl control) {
    final position = _findFreeCell(control.cols, control.rows);
    setState(() {
      final copy = control.copyAt(
        instanceId: 'ctrl_${_controlSeq++}',
        col: position.$1,
        row: position.$2,
      );
      _controls.add(copy);
      _selectedControlId = copy.instanceId;
      _isEditMode = true;
    });
    _saveLayout();
  }

  void _changeVerticalGraphInterval(PlacedControl control, int steps) {
    if (control.type.id != 'vertical_graph' || steps == 0) return;

    final current = control
        .doubleSetting('interval', fallback: 60.0)
        .clamp(10.0, 600.0)
        .roundToDouble();
    final next = (current + steps * 2.0).clamp(10.0, 600.0).toDouble();
    if (next == current) return;

    setState(() => control.settings['interval'] = next);
    _saveLayout();
  }

  void _onVerticalGraphPointerSignal(
    PlacedControl control,
    PointerSignalEvent event,
  ) {
    if (event is! PointerScrollEvent ||
        control.type.id != 'vertical_graph' ||
        _selectedControlId != control.instanceId &&
            _activeControlId != control.instanceId) {
      return;
    }

    final delta = event.scrollDelta.dy;
    if (delta == 0) return;
    final steps = (delta.abs() / 20.0).ceil().clamp(1, 10);
    // Follow the usual wheel convention: scrolling up increases the range.
    _changeVerticalGraphInterval(control, -delta.sign.toInt() * steps);
  }

  void _onVerticalGraphPointerDown(
    PlacedControl control,
    PointerDownEvent event,
  ) {
    if (control.type.id != 'vertical_graph' ||
        _selectedControlId != control.instanceId &&
            _activeControlId != control.instanceId) {
      return;
    }
    if (_verticalGraphGestureControlId != control.instanceId) {
      _verticalGraphPointers.clear();
      _verticalGraphTwoFingerCenter = null;
      _verticalGraphTwoFingerRemainder = 0.0;
      _verticalGraphGestureControlId = control.instanceId;
    }
    _verticalGraphPointers[event.pointer] = event.position;
    if (_verticalGraphPointers.length >= 2) {
      _verticalGraphTwoFingerCenter = _verticalGraphCenter();
      _verticalGraphTwoFingerRemainder = 0.0;
    }
  }

  void _onVerticalGraphPointerMove(
    PlacedControl control,
    PointerMoveEvent event,
  ) {
    if (_verticalGraphGestureControlId != control.instanceId) return;
    final previousCenter = _verticalGraphTwoFingerCenter;
    _verticalGraphPointers[event.pointer] = event.position;
    if (_verticalGraphPointers.length < 2) return;

    final currentCenter = _verticalGraphCenter();
    if (previousCenter == null || currentCenter == null) {
      _verticalGraphTwoFingerCenter = currentCenter;
      return;
    }

    _verticalGraphTwoFingerRemainder += currentCenter.dy - previousCenter.dy;
    _verticalGraphTwoFingerCenter = currentCenter;

    var steps = 0;
    while (_verticalGraphTwoFingerRemainder >= 16.0) {
      steps++;
      _verticalGraphTwoFingerRemainder -= 16.0;
    }
    while (_verticalGraphTwoFingerRemainder <= -16.0) {
      steps--;
      _verticalGraphTwoFingerRemainder += 16.0;
    }
    // A two-finger swipe up also increases the visible time range.
    if (steps != 0) _changeVerticalGraphInterval(control, -steps);
  }

  Offset? _verticalGraphCenter() {
    if (_verticalGraphPointers.length < 2) return null;
    var x = 0.0;
    var y = 0.0;
    for (final position in _verticalGraphPointers.values) {
      x += position.dx;
      y += position.dy;
    }
    return Offset(
      x / _verticalGraphPointers.length,
      y / _verticalGraphPointers.length,
    );
  }

  void _onVerticalGraphPointerEnd(PlacedControl control, int pointer) {
    if (_verticalGraphGestureControlId != control.instanceId) return;
    _verticalGraphPointers.remove(pointer);
    if (_verticalGraphPointers.length < 2) {
      _verticalGraphTwoFingerCenter = null;
      _verticalGraphTwoFingerRemainder = 0.0;
    }
    if (_verticalGraphPointers.isEmpty) {
      _verticalGraphGestureControlId = null;
    }
  }

  Widget _verticalGraphPointerLayer(PlacedControl control, Widget child) {
    final active =
        _selectedControlId == control.instanceId ||
        _activeControlId == control.instanceId;
    if (!active || control.type.id != 'vertical_graph') return child;

    return Listener(
      onPointerSignal: (event) => _onVerticalGraphPointerSignal(control, event),
      onPointerDown: (event) => _onVerticalGraphPointerDown(control, event),
      onPointerMove: (event) => _onVerticalGraphPointerMove(control, event),
      onPointerUp: (event) =>
          _onVerticalGraphPointerEnd(control, event.pointer),
      onPointerCancel: (event) =>
          _onVerticalGraphPointerEnd(control, event.pointer),
      child: child,
    );
  }

  void _onControlDragStart(PlacedControl control) {
    _dragAccum = Offset.zero;
    _dragStartCol = control.col;
    _dragStartRow = control.row;
    setState(() => _selectedControlId = control.instanceId);
  }

  void _onControlDragUpdate(PlacedControl control, Offset delta) {
    // A two-finger gesture on a selected Vertical Graph changes its time
    // window; it must not also move the widget on the edit grid.
    if (control.type.id == 'vertical_graph' &&
        _verticalGraphPointers.length >= 2) {
      return;
    }
    _dragAccum += delta;
    setState(() {
      final size = MediaQuery.of(context).size;
      final maxCols = _gridCols(size);
      final maxRows = _gridRows(size);

      // Convert pixel movement to whole cells using the *effective* cell size
      // (which divides evenly into the screen), so dragging tracks the visible
      // grid regardless of dimensions.
      final colDelta = (_dragAccum.dx / _cellWidth(size)).round();
      final rowDelta = (_dragAccum.dy / _cellHeight(size)).round();

      control.col = (_dragStartCol + colDelta).clamp(
        0,
        (maxCols - control.cols).clamp(0, maxCols),
      );
      control.row = (_dragStartRow + rowDelta).clamp(
        0,
        (maxRows - control.rows).clamp(0, maxRows),
      );
    });
  }

  void _onControlResizeStart(PlacedControl control) {
    _dragAccum = Offset.zero;
    _dragStartCols = control.cols;
    _dragStartRows = control.rows;
    setState(() => _selectedControlId = control.instanceId);
  }

  void _onControlResizeUpdate(PlacedControl control, Offset delta) {
    _dragAccum += delta;
    setState(() {
      final size = MediaQuery.of(context).size;
      final maxCols = _gridCols(size);
      final maxRows = _gridRows(size);

      final colDelta = (_dragAccum.dx / _cellWidth(size)).round();
      final rowDelta = (_dragAccum.dy / _cellHeight(size)).round();

      // At least 1 cell; cannot extend past the grid edge from current origin.
      control.cols = (_dragStartCols + colDelta).clamp(
        1,
        (maxCols - control.col).clamp(1, maxCols),
      );
      control.rows = (_dragStartRows + rowDelta).clamp(
        1,
        (maxRows - control.row).clamp(1, maxRows),
      );
    });
  }

  /// Whether pressing the system Back button (Android) / triggering the
  /// root-route pop gesture (iOS) currently has an in-app dismissal to do
  /// instead of leaving the app. Used by [PopScope] to decide whether to
  /// intercept the back gesture.
  bool get _hasBackDismissTarget =>
      _menuOpen ||
      _selectedControlId != null ||
      _activeControlId != null ||
      _isEditMode;

  /// Handles a back-button press that [PopScope] intercepted (i.e. one that
  /// we chose to consume by setting `canPop: false`). Peels the interaction
  /// layers off one at a time — menu first, then any unlocked/selected
  /// control, then edit mode itself — so a repeated back press eventually
  /// falls through to the default pop (which exits the app on Android's
  /// root route).
  void _handleBackDismiss() {
    if (_menuOpen) {
      _closeMenu();
      return;
    }
    if (_selectedControlId != null || _activeControlId != null) {
      setState(() {
        _selectedControlId = null;
        _activeControlId = null;
      });
      return;
    }
    if (_isEditMode) {
      // Mirror the top-menu / preferences edit-mode toggle: leaving edit
      // mode clears any selection, re-locks controls, and hands the page
      // indicator back to the swipe-driven auto-hide.
      setState(() {
        _isEditMode = false;
        _selectedControlId = null;
        _activeControlId = null;
        _pageIndicatorHideTimer?.cancel();
        _pageIndicatorVisible = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Measure the real menu height after this frame so the pull-down offset
    // matches the content exactly (avoids blank space below the last item).
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureMenu());
    // The template chooser lists the pages of the server layout selected in
    // "Dashboard layouts"; load them the first time edit mode needs them.
    if (_isEditMode && _pageTemplates == null && !_loadingPageTemplates) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_ensurePageTemplates());
      });
    }

    return PopScope(
      // Only intercept the back gesture when there is something on screen
      // to dismiss (open menu, a selected control in edit mode, or an
      // unlocked/"controlled" widget in view mode). Otherwise let the
      // system perform the default pop so Android's Back exits the app.
      canPop: !_hasBackDismissTarget,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackDismiss();
      },
      child: Scaffold(
        backgroundColor: _unlockPageVisible ? Colors.black : null,
        body: Stack(
          children: [
            // Pages (tabs). Swipe horizontally to switch pages in view mode;
            // in edit mode swiping is disabled so controls can be dragged.
            Positioned.fill(
              child: NotificationListener<ScrollNotification>(
                // Track the PageView's horizontal scroll so we can flash the
                // bottom page indicator while the user is actively swiping
                // and fade it back out one second after the swipe settles.
                onNotification: (notification) {
                  if (_isEditMode || _isInterfaceLocked) return false;
                  // Only react to horizontal (page) scroll — the PageView is
                  // horizontal, and nested controls (lists, maps) are vertical
                  // or don't emit ScrollNotifications, so this filter keeps
                  // stray inner-scroll events from re-arming the timer.
                  if (notification.metrics.axis != Axis.horizontal) {
                    return false;
                  }
                  if (notification is ScrollStartNotification ||
                      notification is ScrollUpdateNotification) {
                    _revealPageIndicator();
                  } else if (notification is ScrollEndNotification) {
                    _schedulePageIndicatorHide();
                  }
                  return false;
                },
                child: ScrollConfiguration(
                  behavior: const MouseDragScrollBehavior(),
                  child: PageView.builder(
                    controller: _pageController,
                    physics: _isEditMode || _isBlackLockScreen
                        ? const NeverScrollableScrollPhysics()
                        : const PageScrollPhysics(),
                    itemCount: _pages.length + (_isInterfaceLocked ? 1 : 0),
                    onPageChanged: _onDashboardPageChanged,
                    itemBuilder: (context, index) {
                      if (_isInterfaceLocked && index == 0) {
                        return _buildUnlockPage();
                      }
                      final dashboardPageIndex =
                          index - (_isInterfaceLocked ? 1 : 0);
                      return _buildPageContent(dashboardPageIndex);
                    },
                  ),
                ),
              ),
            ),

            // Edit-mode overlay stays above every dashboard control. It is
            // pointer-transparent so dragging and selecting controls still
            // works underneath the grid.
            if (_isEditMode)
              Positioned.fill(
                child: IgnorePointer(
                  child: Stack(
                    children: [
                      CustomPaint(
                        painter: DashGridPainter(
                          cellWidth: _cellWidth(MediaQuery.of(context).size),
                          cellHeight: _cellHeight(MediaQuery.of(context).size),
                          lineColor: Theme.of(context).colorScheme.onSurface,
                        ),
                        size: Size.infinite,
                      ),
                      Positioned(
                        top: 16,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer.withAlpha(220),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  AppLocalizations.of(context).editMode,
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Page indicator. Shown with more than one page, or in edit mode
            // so a single page's icon can be customized. Visibility is driven
            // entirely by AnimatedOpacity (rather than removing the widget
            // from the tree) so opening/closing the top menu doesn't cause a
            // fade-in "pop" every time the indicator reappears — it merely
            // fades opacity while the menu is open and, if it was visible
            // before, is already at full opacity the instant the menu closes.
            //
            // In view mode the indicator auto-fades one second after the last
            // page swipe; in edit mode it stays fully visible.
            if (!_unlockPageVisible &&
                (_pages.length > 1 || _isEditMode || _isInterfaceLocked))
              Positioned(
                left: 0,
                right: 0,
                bottom: 16,
                child: IgnorePointer(
                  ignoring:
                      _isInterfaceLocked ||
                      _menuOpen ||
                      (!_isEditMode && !_pageIndicatorVisible),
                  child: AnimatedOpacity(
                    duration: _pageIndicatorFadeDuration,
                    opacity: _menuOpen
                        ? 0.0
                        : ((_isEditMode ||
                                  _isInterfaceLocked ||
                                  _pageIndicatorVisible)
                              ? 1.0
                              : 0.0),
                    child: _buildPageIndicator(),
                  ),
                ),
              ),

            if (!_isInterfaceLocked && (_effectiveMenuOffset > 0 || _menuOpen))
              Positioned.fill(
                child: GestureDetector(
                  onTap: _closeMenu,
                  child: Container(color: Colors.black.withAlpha(80)),
                ),
              ),

            if (!_isInterfaceLocked)
              Positioned(
                left: 0,
                right: 0,
                top: _effectiveMenuOffset - _menuHeight,
                child: _buildMenuPanel(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnlockPage() {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final sliderWidth = (MediaQuery.of(context).size.width - 32)
        .clamp(120.0, 320.0)
        .toDouble();

    return GestureDetector(
      key: const ValueKey('interfaceUnlockScreen'),
      behavior: HitTestBehavior.opaque,
      onDoubleTap: _revealUnlockScreen,
      child: ColoredBox(
        color: Colors.black,
        child: SafeArea(
          child: _unlockControlsVisible
              ? Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 36),
                    child: SizedBox(
                      width: sliderWidth,
                      height: 68,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          const handleWidth = 56.0;
                          const inset = 6.0;
                          final maxTravel =
                              (constraints.maxWidth - handleWidth - inset * 2)
                                  .clamp(0.0, double.infinity)
                                  .toDouble();
                          final handleLeft =
                              inset + _unlockSliderProgress * maxTravel;
                          return GestureDetector(
                            key: const ValueKey('interfaceUnlockSlider'),
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragStart: (_) =>
                                _startUnlockScreenIdleTimer(),
                            onHorizontalDragUpdate: (details) {
                              _updateUnlockSlider(details, maxTravel);
                              _startUnlockScreenIdleTimer();
                            },
                            onHorizontalDragEnd: (_) => _finishUnlockSlider(),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF202124),
                                borderRadius: BorderRadius.circular(36),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 58,
                                    ),
                                    child: Text(
                                      l10n.interfaceUnlockInstructions,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(color: Colors.white70),
                                    ),
                                  ),
                                  const Positioned(
                                    right: 10,
                                    child: Icon(
                                      Icons.chevron_right_rounded,
                                      color: Colors.white38,
                                      size: 28,
                                    ),
                                  ),
                                  Positioned(
                                    left: handleLeft,
                                    top: inset,
                                    bottom: inset,
                                    child: Container(
                                      width: handleWidth,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF168A52),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.lock_open_rounded,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                )
              : const SizedBox.expand(),
        ),
      ),
    );
  }

  /// Builds the content (controls + gesture layer) for one page.
  Widget _buildPageContent(int pageIndex) {
    final page = _pages[pageIndex];
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _isInterfaceLocked
                ? null
                : () {
                    if (_menuOpen) {
                      _closeMenu();
                    } else if (_selectedControlId != null ||
                        _activeControlId != null) {
                      setState(() {
                        _selectedControlId = null;
                        _activeControlId = null;
                      });
                    }
                  },
            onVerticalDragStart: _isInterfaceLocked || _menuOpen
                ? null
                : _onDragStart,
            onVerticalDragUpdate: _isInterfaceLocked || _menuOpen
                ? null
                : _onDragUpdate,
            onVerticalDragEnd: _isInterfaceLocked || _menuOpen
                ? null
                : _onDragEnd,
            child: const SizedBox.expand(),
          ),
        ),
        ..._buildPlacedControls(page.controls),
      ],
    );
  }

  /// A row of page-header icons showing the current page position.
  ///
  /// Tapping an inactive page navigates to it. Tapping the active page in edit
  /// mode opens the icon picker to customize its header icon.
  Widget _buildPageIndicator() {
    final theme = Theme.of(context);
    final indicatorCount = _pages.length + (_isInterfaceLocked ? 1 : 0);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(indicatorCount, (i) {
        final isUnlockPage = _isInterfaceLocked && i == 0;
        final dashboardPageIndex = i - (_isInterfaceLocked ? 1 : 0);
        final active = isUnlockPage
            ? _unlockPageVisible
            : dashboardPageIndex == _currentPage;
        final icon = isUnlockPage
            ? Icons.lock_open
            : _pages[dashboardPageIndex].icon;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: active
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerHighest.withAlpha(200),
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _isInterfaceLocked
                  ? null
                  : () {
                      final page = _pages[i];
                      if (active) {
                        if (_isEditMode) _customizePageIcon(page);
                      } else {
                        _pageController.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(
                  horizontal: active ? 12 : 8,
                  vertical: 6,
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: active
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  /// Opens a picker to choose the header icon for [page].
  Future<void> _customizePageIcon(DashPage page) async {
    final selected = await showModalBottomSheet<IconData>(
      context: context,
      showDragHandle: true,
      // Background driven by the theme's bottomSheetTheme (see other sheets).
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).pageIcon,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kPageHeaderIcons.map((icon) {
                    final isCurrent = icon == page.icon;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(icon),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? theme.colorScheme.primaryContainer
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          border: isCurrent
                              ? Border.all(
                                  color: theme.colorScheme.primary,
                                  width: 2,
                                )
                              : null,
                        ),
                        child: Icon(
                          icon,
                          color: isCurrent
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => page.icon = selected);
      _saveLayout();
    }
  }

  /// Builds the positioned control widgets for the given [controls], laid out
  /// by grid cell.
  List<Widget> _buildPlacedControls(List<PlacedControl> controls) {
    // Diameter of the corner affordances (delete button and resize handle).
    // When a control is selected in edit mode, its outer layout box expands
    // around the corners for affordances, while staying within page bounds.
    const double affordanceSize = 32;
    const double overhang = affordanceSize / 2;

    // Effective per-cell dimensions that divide evenly into the screen, so
    // controls tile it with no leftover gap regardless of grid dimensions.
    final size = MediaQuery.of(context).size;
    final cellW = _cellWidth(size);
    final cellH = _cellHeight(size);

    return controls.map((control) {
      final left = control.col * cellW;
      final top = control.row * cellH;
      final width = control.cols * cellW;
      final height = control.rows * cellH;
      final isSelected = _selectedControlId == control.instanceId;
      final isControlled =
          !_isEditMode && _activeControlId == control.instanceId;
      final showAffordances = _isEditMode && isSelected;

      final child = ControlWidget(
        control: control,
        isEditMode: _isEditMode,
        isSelected: isSelected,
        isControlled: isControlled,
        // Stable key so the map (and any other stateful control) keeps its
        // State — e.g. the current zoom level — when the widget is
        // selected/deselected and its surrounding tree is rebuilt.
        mapKey: _keyFor(control.instanceId),
        // In edit mode taps are handled by the outer GestureDetector so we
        // can also ignore the control's internal interactions (e.g. map pan,
        // buttons). Passing null here disables the inner InkWell.
        onTap: null,
      );

      // Expand the layout box around the control for its corner buttons, but
      // clamp that box to the page. Full-page controls otherwise push their
      // buttons outside the Stack's hit-test bounds.
      final outerLeft = showAffordances
          ? (left - overhang).clamp(0.0, size.width).toDouble()
          : left;
      final outerTop = showAffordances
          ? (top - overhang).clamp(0.0, size.height).toDouble()
          : top;
      final outerRight = showAffordances
          ? (left + width + overhang).clamp(0.0, size.width).toDouble()
          : left + width;
      final outerBottom = showAffordances
          ? (top + height + overhang).clamp(0.0, size.height).toDouble()
          : top + height;
      final outerWidth = outerRight - outerLeft;
      final outerHeight = outerBottom - outerTop;
      final controlLeft = left - outerLeft;
      final controlTop = top - outerTop;
      final maxButtonLeft = (outerWidth - affordanceSize)
          .clamp(0.0, double.infinity)
          .toDouble();
      final maxButtonTop = (outerHeight - affordanceSize)
          .clamp(0.0, double.infinity)
          .toDouble();
      final deleteLeft = (left + width - overhang - outerLeft)
          .clamp(0.0, maxButtonLeft)
          .toDouble();
      final deleteTop = (top - overhang - outerTop)
          .clamp(0.0, maxButtonTop)
          .toDouble();
      final resizeLeft = deleteLeft;
      final resizeTop = (top + height - overhang - outerTop)
          .clamp(0.0, maxButtonTop)
          .toDouble();

      return Positioned(
        left: outerLeft,
        top: outerTop,
        width: outerWidth,
        height: outerHeight,
        child: _isInterfaceLocked
            ? IgnorePointer(child: child)
            : _isEditMode
            ? Stack(
                clipBehavior: Clip.none,
                children: [
                  // Keep the control face at its original page position even
                  // when the surrounding layout is clamped at an edge.
                  Positioned(
                    left: controlLeft,
                    top: controlTop,
                    width: width,
                    height: height,
                    child: _verticalGraphPointerLayer(
                      control,
                      GestureDetector(
                        // When the control is selected it owns its drag-to-move
                        // gesture, so swallow pointer events (opaque). While it
                        // is *not* selected there is nothing to drag here, so be
                        // translucent: a vertical swipe starting on the control
                        // then falls through to the fullscreen background gesture
                        // layer that opens the top menu.
                        behavior: isSelected
                            ? HitTestBehavior.opaque
                            : HitTestBehavior.translucent,
                        onTap: () => setState(
                          () => _selectedControlId = control.instanceId,
                        ),
                        onLongPress: () => _showControlMenu(control),
                        // A widget must be selected before it can be moved.
                        // While unselected the first tap only selects it (like
                        // non-editing mode); drag/move gestures are ignored so
                        // an accidental pan can't reposition an unselected
                        // widget.
                        onPanStart: isSelected
                            ? (_) => _onControlDragStart(control)
                            : null,
                        onPanUpdate: isSelected
                            ? (details) =>
                                  _onControlDragUpdate(control, details.delta)
                            : null,
                        onPanEnd: isSelected ? (_) => _saveLayout() : null,
                        // Swallow every pointer event before it reaches the
                        // control's own contents so its internal interactions
                        // (map pan/zoom, buttons, list scroll, etc.) are
                        // disabled while the user is arranging the dashboard.
                        child: IgnorePointer(child: child),
                      ),
                    ),
                  ),
                  // Delete button — centered on the top-right corner of the
                  // control. Rendered here (at the enlarged outer layer) so
                  // its full circular area is inside a hittable region.
                  if (showAffordances)
                    Positioned(
                      left: deleteLeft,
                      top: deleteTop,
                      width: affordanceSize,
                      height: affordanceSize,
                      child: _CornerButton(
                        icon: Icons.close,
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.errorContainer,
                        foregroundColor: Theme.of(
                          context,
                        ).colorScheme.onErrorContainer,
                        onPressed: () => _deleteControl(control.instanceId),
                      ),
                    ),
                  // Resize handle — centered on the bottom-right corner of
                  // the control. Same trick: laid out at the very edge of
                  // the enlarged box so every pixel of it receives gestures.
                  if (showAffordances)
                    Positioned(
                      left: resizeLeft,
                      top: resizeTop,
                      width: affordanceSize,
                      height: affordanceSize,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (_) => _onControlResizeStart(control),
                        onPanUpdate: (details) =>
                            _onControlResizeUpdate(control, details.delta),
                        onPanEnd: (_) => _saveLayout(),
                        child: Center(
                          child: _ResizeHandle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                ],
              )
            : (isControlled
                  // Unlocked ("controlled") widget on the current page: let its
                  // internal interactions (map pan/zoom, buttons, list scroll,
                  // etc.) receive pointer events normally. Tapping outside the
                  // control re-locks it (handled by the background gesture
                  // layer above).
                  ? _verticalGraphPointerLayer(control, child)
                  // Default state: the widget is locked and fully static —
                  // acts as a drawable readout only. Data readouts take no
                  // pointer events at all, so touches fall through to whatever
                  // is drawn beneath them; widget controls keep the long-press
                  // that flips them into the unlocked ("controlled") state.
                  : ViewModeControl(
                      control: control,
                      onUnlock: () {
                        setState(() {
                          _activeControlId = control.instanceId;
                        });
                      },
                      child: child,
                    )),
      );
    }).toList();
  }

  Widget _buildMenuPanel() {
    final maxMenuHeight = MediaQuery.of(context).size.height * 0.88;
    return Container(
      key: _menuKey,
      constraints: BoxConstraints(maxHeight: maxMenuHeight),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(100),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Draggable handle region: drag up (or fling up) to close.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _closeMenu,
              onVerticalDragStart: _onCloseDragStart,
              onVerticalDragUpdate: _onCloseDragUpdate,
              onVerticalDragEnd: _onCloseDragEnd,
              child: SizedBox(
                height: 48 + MediaQuery.of(context).padding.top,
                width: double.infinity,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(120),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Menu items — wraps content, scrolls only if it exceeds the cap.
            Flexible(
              child: DashboardMenuContent(
                isEditMode: _isEditMode,
                canLockInterface: _canLockInterface,
                pageIndex: _currentPage,
                pageCount: _pages.length,
                gridSize: _gridSize,
                controlCount: _controls.length,
                onGridSizeChanged: (value) {
                  setState(() => _gridSize = value);
                  _saveLayout();
                },
                onToggleEditMode: () => _onMenuAction('toggle_edit'),
                onAddControl: () => _onMenuAction('add_control'),
                onApplyPageTemplate: (template) {
                  _closeMenu();
                  unawaited(_applyPageTemplate(template));
                },
                pageTemplates: _pageTemplates ?? const <PageLayoutTemplate>[],
                pageTemplatesLoading: _loadingPageTemplates,
                pageTemplateSourceName: _pageTemplateSourceName,
                onAddPage: () => _onMenuAction('add_page'),
                onDeletePage: () {
                  _closeMenu();
                  _deleteCurrentPage();
                },
                onClearAll: () {
                  _closeMenu();
                  _clearAllControls();
                },
                onLockInterface: () => _onMenuAction('lock_interface'),
                onOpenPreferences: () => _onMenuAction('preferences'),
                onOpenLayoutManager: () => _onMenuAction('layout_manager'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small draggable handle used to resize a selected control by its
/// bottom-right corner.
class _ResizeHandle extends StatelessWidget {
  final Color color;

  const _ResizeHandle({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(80),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Icon(Icons.open_in_full, size: 16, color: Colors.white),
    );
  }
}

/// A circular tappable button rendered at a control's corner. The button
/// itself fills its parent square so every pixel of the visual glyph is
/// hittable — used for the "delete control" affordance in edit mode.
class _CornerButton extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onPressed;

  const _CornerButton({
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Center(child: Icon(icon, size: 18, color: foregroundColor)),
      ),
    );
  }
}

class DashGridPainter extends CustomPainter {
  /// Effective cell width/height that divide evenly into the canvas, so the
  /// painted grid lines land exactly on the same boundaries used to lay out
  /// controls (no leftover partial cell at the right/bottom edge).
  final double cellWidth;
  final double cellHeight;

  /// Base color for the grid lines. Derived from the current theme so the grid
  /// is visible on both dark and light backgrounds (hardcoded white was
  /// invisible in light mode).
  final Color lineColor;

  DashGridPainter({
    required this.cellWidth,
    required this.cellHeight,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor.withAlpha(90)
      ..strokeWidth = 0.5;

    final dashPaint = Paint()
      ..color = lineColor.withAlpha(55)
      ..strokeWidth = 0.5;

    // Integer cell counts; the grid divides the canvas evenly by construction.
    final cols = cellWidth > 0 ? (size.width / cellWidth).round() : 0;
    final rows = cellHeight > 0 ? (size.height / cellHeight).round() : 0;

    // Draw solid grid lines on exact cell boundaries (i == cols/rows lands on
    // the far edge precisely).
    for (int i = 0; i <= cols; i++) {
      final x = i == cols ? size.width : i * cellWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (int i = 0; i <= rows; i++) {
      final y = i == rows ? size.height : i * cellHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Draw dashed sub-grid lines at half-cell intervals (only when cells are
    // large enough for the extra detail to be legible).
    if (cellWidth >= 30) {
      for (int i = 0; i < cols; i++) {
        final x = (i + 0.5) * cellWidth;
        _drawDashedLine(
          canvas,
          Offset(x, 0),
          Offset(x, size.height),
          dashPaint,
        );
      }
    }
    if (cellHeight >= 30) {
      for (int i = 0; i < rows; i++) {
        final y = (i + 0.5) * cellHeight;
        _drawDashedLine(canvas, Offset(0, y), Offset(size.width, y), dashPaint);
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const dashWidth = 4.0;
    const dashGap = 4.0;
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final len = dx == 0 ? dy.abs() : dx.abs();
    final dirX = dx == 0 ? 0.0 : dx.sign;
    final dirY = dy == 0 ? 0.0 : dy.sign;

    double drawn = 0;
    while (drawn < len) {
      final segment = (drawn + dashWidth > len) ? len - drawn : dashWidth;
      final from = Offset(start.dx + drawn * dirX, start.dy + drawn * dirY);
      final to = Offset(from.dx + segment * dirX, from.dy + segment * dirY);
      canvas.drawLine(from, to, paint);
      drawn += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(DashGridPainter oldDelegate) {
    return cellWidth != oldDelegate.cellWidth ||
        cellHeight != oldDelegate.cellHeight ||
        lineColor != oldDelegate.lineColor;
  }
}

/// Editable latitude/longitude inputs for the simulated-flight start point
/// (debug only). Commits valid coordinates to [DebugSettings.setSimStartLocation]
/// on submit / focus loss; invalid input is reverted on the next rebuild.
class _SimStartLocationFields extends StatefulWidget {
  const _SimStartLocationFields();

  @override
  State<_SimStartLocationFields> createState() =>
      _SimStartLocationFieldsState();
}

class _SimStartLocationFieldsState extends State<_SimStartLocationFields> {
  late final TextEditingController _latCtrl;
  late final TextEditingController _lonCtrl;

  @override
  void initState() {
    super.initState();
    _latCtrl = TextEditingController(
      text: DebugSettings.instance.simStartLat.toStringAsFixed(6),
    );
    _lonCtrl = TextEditingController(
      text: DebugSettings.instance.simStartLon.toStringAsFixed(6),
    );
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lonCtrl.dispose();
    super.dispose();
  }

  void _commit() {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    final current = DebugSettings.instance;
    if (lat != null && lon != null) {
      current.setSimStartLocation(lat, lon);
    }
    _syncFields();
  }

  void _setStartLocation(double latitude, double longitude) {
    DebugSettings.instance.setSimStartLocation(latitude, longitude);
    _syncFields();
  }

  void _syncFields() {
    final current = DebugSettings.instance;
    _latCtrl.text = current.simStartLat.toStringAsFixed(6);
    _lonCtrl.text = current.simStartLon.toStringAsFixed(6);
  }

  Future<(double, double)?> _getCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          !await Geolocator.isLocationServiceEnabled()) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return (position.latitude, position.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> _useCurrentLocation() async {
    final location = await _getCurrentLocation();
    if (!mounted) return;
    if (location == null) {
      AppNotice.show(AppLocalizations.of(context).simStartGpsFailed);
      return;
    }
    _setStartLocation(location.$1, location.$2);
  }

  Future<void> _pickStartLocationOnMap() async {
    _commit();
    final settings = DebugSettings.instance;
    final location = await showMapPickerSheet(
      context,
      initialLat: settings.simStartLat,
      initialLon: settings.simStartLon,
    );
    if (!mounted || location == null) return;
    _setStartLocation(location.$1, location.$2);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    const inputType = TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    );
    return Padding(
      padding: const EdgeInsets.only(left: 40, bottom: 8, top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.simStartLocation,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _latCtrl,
                  keyboardType: inputType,
                  decoration: InputDecoration(
                    labelText: l10n.simStartLatitude,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onEditingComplete: _commit,
                  onTapOutside: (_) => _commit(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _lonCtrl,
                  keyboardType: inputType,
                  decoration: InputDecoration(
                    labelText: l10n.simStartLongitude,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onEditingComplete: _commit,
                  onTapOutside: (_) => _commit(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: _useCurrentLocation,
                icon: const Icon(Icons.my_location, size: 18),
                label: Text(l10n.simStartUseCurrentLocation),
              ),
              TextButton.icon(
                onPressed: _pickStartLocationOnMap,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: Text(l10n.simStartPickOnMap),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
