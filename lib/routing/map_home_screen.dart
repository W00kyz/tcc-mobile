import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show MapController, TileProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'package:route_monitor/appeals/released_stop_listener.dart';
import 'package:route_monitor/execution/task_dialog.dart';
import 'package:route_monitor/gamification/full_card_trigger.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/monitoring/silence_banner.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/permissions/permission_states.dart';
import 'package:route_monitor/routing/batch_allocation.dart';
import 'package:route_monitor/routing/batch_card_model.dart';
import 'package:route_monitor/routing/building_card_model.dart';
import 'package:route_monitor/routing/building_sheet.dart';
import 'package:route_monitor/routing/camera_glide.dart';
import 'package:route_monitor/routing/campus_map.dart';
import 'package:route_monitor/routing/day_local_state.dart';
import 'package:route_monitor/routing/day_state_panels.dart';
import 'package:route_monitor/routing/floor_actions.dart';
import 'package:route_monitor/routing/home_notices.dart';
import 'package:route_monitor/routing/home_top_bar.dart';
import 'package:route_monitor/routing/live_approach.dart';
import 'package:route_monitor/routing/location_presence.dart';
import 'package:route_monitor/routing/location_service.dart';
import 'package:route_monitor/routing/released_cleanup.dart';
import 'package:route_monitor/routing/route_providers.dart';
import 'package:route_monitor/routing/route_repository.dart';
import 'package:route_monitor/routing/route_shimmer.dart';
import 'package:route_monitor/routing/selected_building.dart';
import 'package:route_monitor/routing/start_availability.dart';
import 'package:route_monitor/sync/location_refusal_listener.dart';
import 'package:route_monitor/sync/sync_providers.dart';
import 'package:route_monitor/sync/sync_snackbars.dart';
import 'package:route_monitor/ui/app_theme.dart';
import 'package:route_monitor/ui/floor_card.dart';
import 'package:route_monitor/ui/map_sheet.dart';
import 'package:route_monitor/ui/motion.dart';
import 'package:route_monitor/ui/snackbar_lane.dart';
import 'package:route_monitor/ui/sync_indicator.dart';

/// How far above the system bar "Minha posição" and the snackbars sit when
/// the building sheet is hidden.
const double _hiddenSheetReach = 24;

/// Below this the map's camera keeps clear of the top bar and the chips.
const double _topOverlayHeight = 150;

/// The home (`/rota`, redesign §6.2): the campus map edge to edge, the top
/// bar and chips floating over it, and the three-height sheet with the day's
/// state — the selected building's floor card and its scan button while the
/// route is worked (no sheet until a pin is tapped, and the worker can hide
/// it again); before it starts (or while paused), only the start button.
///
///     GoRoute(path: '/rota', builder: (_, _) => const MapHomeScreen())
class MapHomeScreen extends ConsumerStatefulWidget {
  const MapHomeScreen({super.key, this.mapTileProvider});

  /// Forwarded to [CampusMap] as its base-tile override. Null in production,
  /// so the map loads the bundled offline PMTiles. Widget tests inject a
  /// no-op provider here to keep vector_map_tiles' real tile pipeline (and
  /// the timers it schedules) out of `flutter_test`.
  final TileProvider? mapTileProvider;

  @override
  ConsumerState<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends ConsumerState<MapHomeScreen>
    with SingleTickerProviderStateMixin {
  final MapController _map = MapController();
  late final CameraGlide _glide;
  final DraggableScrollableController _sheet = DraggableScrollableController();
  late final SnackbarLane _lane = SnackbarLane(
    contextOf: () => mounted ? context : null,
    sheet: _sheet,
    startBarReach: _bottomReach,
    bodyHeight: () => _bodyHeight,
  );

  /// The height the home was last laid out in (above the tabs' bottom bar,
  /// so shorter than the screen); null before the first build. As last
  /// built, like [_startBar].
  double? _bodyHeight;

  /// The start bar shown in place of a sheet, as last built; null while a
  /// sheet shows.
  StartBarContent? _startBar;

  /// The day has no route and no start (not a service day): the notice chip
  /// shows instead of a sheet. As last built, like [_startBar].
  bool _noService = false;

  /// A route is worked but no building is selected: no sheet, the map whole.
  /// As last built, like [_startBar].
  bool _sheetHidden = false;

  /// Fires when the start button's countdown window opens, to rebuild the
  /// bar from the "not open yet" caption to the ticking button.
  Timer? _countdownOpens;

  /// The pins last drawn, so the stamp listener finds the stop's building.
  List<DayBuilding> _buildings = const [];

  /// Where the lane is lent to the stop flows; kept to give it back.
  late final HomeSnackbarLaneSlot _laneSlot;

  /// Whether this mount already warned about a missing permission: once per
  /// mount, so a later re-read of the states never repeats it.
  bool _warnedAboutPermissions = false;

  @override
  void initState() {
    super.initState();
    _glide = CameraGlide(_map, vsync: this);
    _laneSlot = ref.read(homeSnackbarLaneProvider)..attach(_lane);
    // The dot as the map opens: with a route in progress the feed is off
    // and the position reporter only reads the GPS a full interval later, so
    // without this the worker sees no dot until they tap "Minha posição".
    // Silent and without moving the camera — the worker asked for neither.
    // IMPORTANT: [_readPosition] reads only while the location is shared; the
    // service would otherwise ask the OS for the permission, and the map
    // only ever warns about a missing one.
    unawaited(_readPosition());
    ref
      ..listenManual<AsyncValue<PermissionStates>>(
        permissionStatesProvider,
        (_, _) => _warnAboutMissingPermissions(),
        fireImmediately: true,
      )
      ..listenManual<AsyncValue<MyDay>>(
        myDayProvider,
        (_, _) => _warnAboutMissingPermissions(),
        fireImmediately: true,
      );
  }

  @override
  void dispose() {
    _countdownOpens?.cancel();
    _laneSlot.detach(_lane);
    _glide.dispose();
    _map.dispose();
    _sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clearSelectionOnNewBatch();
    // The worker's dot follows the device as soon as the location is shared,
    // even before the route starts.
    ref
      ..watch(workerPositionFeedProvider)
      ..listen<String?>(lastStampedStopProvider, (_, stopId) {
        if (stopId != null) _onStamped(stopId);
      })
      ..listen<String?>(lastImpededStopProvider, (_, stopId) {
        if (stopId != null) _onStamped(stopId);
      });
    final dayAsync = ref.watch(myDayProvider);
    final day = dayAsync.value;
    final now = ref.read(startClockProvider)();
    _startBar = startBarOf(
      day,
      deviceNow: now,
      locationShared: ref.watch(locationSharingProvider).value ?? false,
    );
    _noService = day != null && day.route == null && _startBar == null;
    _rebuildWhenCountdownOpens(day, now);
    // Watched here so the automatic next-batch pull lives as long as the
    // screen does (spec §6.4), and its offline panel shows in the sheet.
    final nextBatch = ref.watch(batchAllocationProvider);
    final route = dayAsync.value?.route;
    final local = route == null
        ? const <String, LocalStopState>{}
        : watchLocalStates(ref, route);
    final pendingSync = _isWorked(route)
        ? watchPendingSyncStops(ref, route!)
        : const <String>{};
    // The batch's card still feeds the full card and the day log (the
    // gamification counts by batch).
    final card = _isWorked(route)
        ? buildBatchCard(route!, local, pendingSync)
        : null;
    final buildings = _buildings = _dayBuildings(route, local, pendingSync);
    final selectedId = ref.watch(selectedBuildingProvider);
    final pinned = buildings.any((b) => b.buildingId == selectedId)
        ? selectedId
        : null;
    _sheetHidden =
        buildings.isNotEmpty &&
        pinned == null &&
        nextBatch != NextBatchState.waitingForNetwork;
    return PopScope(
      canPop: pinned == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSelection();
      },
      child: Scaffold(
        body: _listeners(
          SyncSnackbars(
            routeId: route?.id,
            lane: _lane,
            // The full card when the batch's last stamp lands, and the day
            // log (redesign §6.8).
            child: FullCardTrigger(
              card: card,
              routeId: route?.id,
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Positioned.fill(
                      child: _campusMap(
                        route,
                        card,
                        buildings,
                        pinned,
                        constraints,
                      ),
                    ),
                    _topOverlay(route, local),
                    _myPositionButton(constraints.maxHeight),
                    if (!_sheetHidden)
                      _sheetFor(dayAsync, local, buildings, pinned, nextBatch),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Nothing else rebuilds the home while the clock alone moves the start
  /// button from "O expediente ainda não abriu." to its countdown.
  void _rebuildWhenCountdownOpens(MyDay? day, DateTime now) {
    _countdownOpens?.cancel();
    final wait = day == null ? null : untilCountdown(day, deviceNow: now);
    if (wait == null) return;
    _countdownOpens = Timer(wait, () {
      if (mounted) setState(() {});
    });
  }

  /// The snackbar listeners over [body]: the "Contestar" offer when a late
  /// write finds its stop released (spec §7.5), and "Conclusão recusada em …"
  /// when the server refuses a place's completion (spec locais-externos §6).
  Widget _listeners(Widget body) => ReleasedStopListener(
    lane: _lane,
    child: LocationRefusalListener(lane: _lane, child: body),
  );

  /// No sheet over the map: the start bar shows instead, or the building
  /// sheet is hidden.
  bool get _noSheet => _startBar != null || _sheetHidden || _noService;

  /// The day once read (a reload keeps showing it); while the first read
  /// fails — Riverpod retries it meanwhile — the error and "Tentar de novo";
  /// before it, the card's skeleton.
  Widget _sheetFor(
    AsyncValue<MyDay> dayAsync,
    Map<String, LocalStopState> local,
    List<DayBuilding> buildings,
    String? pinned,
    NextBatchState nextBatch,
  ) {
    final day = dayAsync.value;
    if (day != null) {
      return _daySheet(day, local, buildings, pinned, nextBatch);
    }
    if (dayAsync.hasError) return _panelSheet(const LoadErrorPanel());
    return _panelSheet(const CardSkeleton());
  }

  /// What the map, "Minha posição" and the snackbars clear at the bottom
  /// when no sheet shows: the start bar (with its caption, if any), or just
  /// the system bar and some air once the worker hid the building sheet.
  double _bottomReach(BuildContext context) {
    if (_startBar != null) {
      return startBarHeight(context, withCaption: _startBar?.caption != null);
    }
    if (_noService) {
      final inset = MediaQuery.paddingOf(context).bottom;
      return (inset > 16 ? inset : 16) + kStartBarCaptionHeight;
    }
    return MediaQuery.paddingOf(context).bottom + _hiddenSheetReach;
  }

  /// One snackbar per mount when a required permission is off (the worker
  /// took it back in the system settings); "always" is optional, so its
  /// absence says nothing. Posted after the frame: the lane needs the
  /// scaffold, which the first build has not laid out yet.
  ///
  /// Waits for the day too (data or error): while it loads, the skeleton
  /// sheet is up and lifts the snackbar to the half line, where it would
  /// stay once the start bar replaces the sheet, over "Minha posição".
  void _warnAboutMissingPermissions() {
    final states = ref.read(permissionStatesProvider).value;
    final day = ref.read(myDayProvider);
    if (states == null || _warnedAboutPermissions) return;
    if (!day.hasValue && !day.hasError) return;
    _warnedAboutPermissions = true;
    if (allRequiredGranted(states)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _lane.show(SnackKind.action, AppStrings.permissionsMissingSnack);
    });
  }

  /// A new batch (or route) starts with no building highlighted: a
  /// selection left from the last batch would still dim the pins and
  /// underline a building when the next batch is in the same one (the
  /// common case).
  void _clearSelectionOnNewBatch() {
    ref.listen<AsyncValue<MyDay>>(myDayProvider, (previous, next) {
      forgetReleasedStops(ref, next.value?.route);
      final before = previous?.value?.route;
      final after = next.value?.route;
      if (before?.id == after?.id &&
          before?.currentBatch == after?.currentBatch) {
        return;
      }
      _clearSelection();
      _forgetStamp();
    });
  }

  /// A route whose batch is on the map: anything but paused or done.
  bool _isWorked(RouteSummary? route) =>
      route != null && route.status != 'PAUSED' && route.status != 'DONE';

  /// The day's pins: every batch's buildings, numbered in route order, while
  /// a batch is on the map. The impeded stops come from the local outbox, so
  /// an impediment greys its pin at once, offline too.
  List<DayBuilding> _dayBuildings(
    RouteSummary? route,
    Map<String, LocalStopState> local,
    Set<String> pendingSync,
  ) {
    if (!_isWorked(route)) return const [];
    final impeded =
        ref.watch(impededStopIdsProvider(route!.id)).value ?? const <String>{};
    return buildDayBuildings(route, local, impeded, pendingSync);
  }

  Widget _campusMap(
    RouteSummary? route,
    BatchCard? card,
    List<DayBuilding> buildings,
    String? selectedBuildingId,
    BoxConstraints constraints,
  ) {
    final top = MediaQuery.paddingOf(context).top + _topOverlayHeight;
    _bodyHeight = constraints.maxHeight;
    return CampusMap(
      data: card == null
          ? RouteMapData(stops: const [], legs: const [])
          : buildRouteMapData(
              route!,
              buildings: buildings,
              approach: watchLiveApproach(ref, route, buildings),
              worker: ref.watch(workerPositionProvider),
            ),
      buildings: buildings,
      selectedBuildingId: selectedBuildingId,
      workerPosition: ref.watch(workerPositionProvider),
      controller: _map,
      onPinTap: _selectBuilding,
      onMapTap: _clearSelection,
      // Symmetric: each pin's name is centred above its pin head, so it
      // overhangs both sides equally.
      overlayPadding: EdgeInsets.fromLTRB(
        48,
        top,
        48,
        _noSheet
            ? _bottomReach(context) + 24
            : constraints.maxHeight * kMapSheetInitial + 24,
      ),
      tileProviderOverride: widget.mapTileProvider,
      shimmer: ref.watch(routeShimmerProvider),
    );
  }

  /// The top bar, then the chips, inside the status-bar inset only.
  Widget _topOverlay(RouteSummary? route, Map<String, LocalStopState> local) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _topBar(route, local),
              // Renders itself only while the worker is silent (spec §7.3).
              const SilenceBanner(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(RouteSummary? route, Map<String, LocalStopState> local) {
    if (route == null) return const HomeTopBar();
    return HomeTopBar(
      route: route,
      done: dayDoneCount(route, local),
      total: route.stops.where((s) => s.status != 'RELEASED').length,
      syncSlot: route.status == 'IN_PROGRESS'
          ? RouteSyncIndicator(routeId: route.id)
          : null,
    );
  }

  /// "Minha posição", at the right just above the sheet (or the start bar,
  /// or the bottom edge once the sheet is hidden); hidden while the sheet is
  /// open past half, where it would sit under the top bar.
  Widget _myPositionButton(double height) {
    final hasSheet = !_noSheet;
    return ListenableBuilder(
      listenable: _sheet,
      builder: (context, _) {
        final size = _sheet.isAttached ? _sheet.size : kMapSheetInitial;
        final p =
            Theme.of(context).extension<FieldPalette>() ?? FieldPalette.light;
        final above = hasSheet ? height * size : _bottomReach(context);
        return Positioned(
          right: 16,
          bottom: above + 16,
          child: _PopSwitch(
            visible: !hasSheet || size <= kMapSheetInitial + 0.05,
            child: _recenterButton(p),
          ),
        );
      },
    );
  }

  /// Centres on the worker's dot, so it works only while the location is
  /// shared. A FloatingActionButton keeps its colours when disabled, so the
  /// off look (opaque, flat, muted icon) is set by hand.
  Widget _recenterButton(FieldPalette p) {
    final sharing = ref.watch(locationSharingProvider).value ?? false;
    return FloatingActionButton(
      heroTag: null,
      backgroundColor: sharing ? p.white : p.paper,
      foregroundColor: sharing ? p.brand : p.muted,
      elevation: sharing ? null : 0,
      tooltip: sharing
          ? AppStrings.myPositionTooltip
          : AppStrings.myPositionOffTooltip,
      onPressed: sharing ? _centerOnMe : null,
      child: const Icon(Icons.my_location),
    );
  }

  /// One state per moment of the day: no service, no route yet or paused
  /// (the start bar, no sheet), a route to work, nothing left.
  Widget _daySheet(
    MyDay day,
    Map<String, LocalStopState> local,
    List<DayBuilding> buildings,
    String? pinned,
    NextBatchState nextBatch,
  ) {
    final start = _startBar;
    if (start != null) {
      return StartDayBar(
        label: start.label,
        caption: start.caption,
        availability: start.availability,
      );
    }
    final route = day.route;
    if (route == null) return const NoServiceNotice();
    return switch (route.status) {
      // Final: a finished route is not reopened from the app (spec §2).
      'DONE' => _panelSheet(DonePanel(doneToday: dayDoneCount(route, local))),
      _ => _buildingSheet(route, buildings, pinned, nextBatch),
    };
  }

  Widget _panelSheet(Widget panel) => MapSheet(
    controller: _sheet,
    header: panel,
    body: const SizedBox.shrink(),
  );

  /// The route being worked: the tapped building's header, floor card and
  /// scan button. With no building tapped the build leaves the sheet out
  /// ([_sheetHidden]), bar the next-batch offline notice, which has no
  /// building to hang on.
  Widget _buildingSheet(
    RouteSummary route,
    List<DayBuilding> buildings,
    String? pinned,
    NextBatchState nextBatch,
  ) {
    final offline = nextBatch == NextBatchState.waitingForNetwork;
    final building = buildings.where((b) => b.buildingId == pinned).firstOrNull;
    if (building == null) {
      return _panelSheet(
        offline ? const NextBatchOfflinePanel() : const CardSkeleton(),
      );
    }
    return MapSheet(
      controller: _sheet,
      onDismissed: _clearSelection,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offline) const NextBatchOfflinePanel(),
          BuildingSheetHeader(
            building: building,
            selected:
                building.buildingId != nextBuilding(buildings)?.buildingId,
          ),
        ],
      ),
      body: _floorCard(route, building),
      stickyFooter: scanFooterFor(route, buildings, building),
    );
  }

  Widget _floorCard(RouteSummary route, DayBuilding building) => FloorCard(
    key: ValueKey('floor-card-of-${building.buildingId}'),
    building: building,
    onSlotTap: (slot, _) => showSlotTask(context, ref, route, slot),
    animateStopId: ref.watch(lastStampedStopProvider),
    animateImpededStopId: ref.watch(lastImpededStopProvider),
  );

  /// After a stamp (done or impossible, redesign §6.6): the stop's building
  /// is selected — a building tapped before does not hold the sheet (final
  /// review I-5), and a hidden sheet comes back — the map centres on it and
  /// the sheet comes to half height, where its floor card, and the stamp
  /// falling on it, show.
  void _onStamped(String stopId) {
    final building = _buildings
        .where(
          (b) => b.floors.any((f) => f.slots.any((s) => s.stopId == stopId)),
        )
        .firstOrNull;
    if (building == null) return _clearSelection();
    ref.read(selectedBuildingProvider.notifier).select(building.buildingId);
    _glideTo(building.position);
    _sheetToHalf();
  }

  /// Pin tap: select the building, centre the map on it and bring the sheet
  /// to half height, showing that building's floor card.
  void _selectBuilding(DayBuilding building) {
    ref.read(selectedBuildingProvider.notifier).select(building.buildingId);
    _forgetStamp();
    _glideTo(building.position);
    _sheetToHalf();
  }

  /// Brings an open sheet to half height; a sheet still to be built starts
  /// there.
  void _sheetToHalf() {
    if (!_sheet.isAttached) return;
    unawaited(
      _sheet.animateTo(
        kMapSheetInitial,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  void _glideTo(LatLng target) =>
      _glide.centerOn(target, reduced: reducedMotion(context));

  void _clearSelection() => ref.read(selectedBuildingProvider.notifier).clear();

  /// A stamp falls once: a card rebuilt later (a pin tap, a new batch) must
  /// not replay it.
  void _forgetStamp() {
    ref.read(lastStampedStopProvider.notifier).clear();
    ref.read(lastImpededStopProvider.notifier).clear();
  }

  /// Centres on the worker's dot; with none yet, one GPS read draws it first.
  Future<void> _centerOnMe() async {
    final position = ref.read(workerPositionProvider) ?? await _readPosition();
    if (!mounted) return;
    if (position == null) {
      _lane.show(SnackKind.action, AppStrings.routeLocationUnavailable);
      return;
    }
    _glideTo(position);
  }

  /// One GPS read into the worker's dot; null when there is none now, and
  /// without reading when the location is not shared: the service would ask
  /// the OS for the permission, which the map never does.
  Future<LatLng?> _readPosition() async {
    try {
      if (!await ref.read(locationPresenceProvider).isSharing()) return null;
      if (!mounted) return null;
      final here = await ref
          .read(locationServiceProvider)
          .getCurrentPosition(purpose: LocationPurpose.tracking);
      if (!mounted) return null;
      final position = LatLng(here.latitude, here.longitude);
      ref.read(workerPositionProvider.notifier).update(position);
      return position;
      // Deliberately broad, like the check-in's GPS read: any failure means
      // "no position now", never a crash.
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return null;
    }
  }
}

/// Shows [child] by popping it in and takes it away by shrinking it out,
/// leaving nothing in the tree once hidden.
class _PopSwitch extends StatelessWidget {
  const _PopSwitch({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionDuration(context, kMotionFast),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(scale: animation, child: child),
    ),
    child: visible
        ? KeyedSubtree(key: const ValueKey('pop-visible'), child: child)
        : const SizedBox.shrink(key: ValueKey('pop-hidden')),
  );
}
