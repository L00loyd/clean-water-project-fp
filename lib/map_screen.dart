import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'app_theme.dart';
import 'add_water_point_screen.dart';
import 'database/database_helper.dart';
import 'profile_screen.dart';
import 'store.dart';
import 'water_point.dart';
import 'water_point_detail_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _mapController = MapController();
  WaterPointType? _filter; // null = show all
  bool _showList = false; // false = map view, true = list view
  LatLng? _userLocation;
  bool _locating = false;
  bool _tilesFailed = false; // map tiles could not be downloaded
  bool _offlineDismissed = false; // user closed the offline banner

  /// The database query the FutureBuilder is waiting on.
  late Future<List<WaterPoint>> _pointsFuture;

  @override
  void initState() {
    super.initState();
    _pointsFuture = DatabaseHelper.instance.getAllWaterPoints();
    PointsStore.revision.addListener(_reload);
  }

  @override
  void dispose() {
    PointsStore.revision.removeListener(_reload);
    super.dispose();
  }

  /// Run the query again (after add/edit/delete, or when Retry is tapped).
  void _reload() {
    if (!mounted) return;
    setState(() {
      _pointsFuture = DatabaseHelper.instance.getAllWaterPoints();
    });
  }

  List<WaterPoint> _applyFilter(List<WaterPoint> all) =>
      _filter == null ? all : all.where((p) => p.type == _filter).toList();

  void _openDetail(WaterPoint point) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WaterPointDetailScreen(point: point)),
    );
  }

  void _showPreview(WaterPoint point) {
    _mapController.move(point.location, 15);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.primary.withAlpha(30),
                  child: Icon(point.type.icon, color: AppTheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    point.name,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.circle, size: 12, color: point.status.color),
                const SizedBox(width: 6),
                Text(point.status.label),
                const SizedBox(width: 16),
                const Icon(Icons.schedule, size: 16, color: Colors.black54),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    point.openingHours,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(point.address, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                _openDetail(point);
              },
              child: const Text('View Details'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAdd() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddWaterPointScreen()),
    );
  }

  void _showLocationMessage(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: actionLabel == null || onAction == null
              ? null
              : SnackBarAction(label: actionLabel, onPressed: onAction),
        ),
      );
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showLocationMessage(
          'Location services are off. Turn them on and try again.',
          actionLabel: 'Settings',
          onAction: () async {
            await Geolocator.openLocationSettings();
          },
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _showLocationMessage(
          'Location permission was denied. Allow it to find your position.',
        );
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _showLocationMessage(
          'Location permission is blocked. Enable it in app settings.',
          actionLabel: 'Settings',
          onAction: () async {
            await Geolocator.openAppSettings();
          },
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final location = LatLng(position.latitude, position.longitude);

      if (!mounted) return;
      setState(() => _userLocation = location);
      _mapController.move(location, 15);
    } on TimeoutException {
      _showLocationMessage(
        'Could not get your location in time. Please try again.',
      );
    } on LocationServiceDisabledException {
      _showLocationMessage(
        'Location services are off. Turn them on and try again.',
      );
    } on PermissionDeniedException {
      _showLocationMessage(
        'Location permission is needed to find your position.',
      );
    } on PlatformException {
      _showLocationMessage(
        'Unable to get your location. Check your device settings and try again.',
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shah Alam Water Map'),
        backgroundColor: Colors.white,
        actions: [
          TextButton.icon(
            icon: Icon(_showList ? Icons.map_outlined : Icons.list_alt),
            label: Text(_showList ? 'Map' : 'List'),
            onPressed: () => setState(() => _showList = !_showList),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'My profile',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<WaterPoint>>(
        future: _pointsFuture,
        builder: (context, snapshot) {
          // 1. LOADING - no data yet, still waiting on the database.
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const _StatusView(
              loading: true,
              message: 'Loading water points...',
            );
          }

          // 2. ERROR - the query failed.
          if (snapshot.hasError) {
            return _StatusView(
              icon: Icons.error_outline,
              message: 'Could not load water points.\nPlease try again.',
              actionLabel: 'Retry',
              onAction: _reload,
            );
          }

          final all = snapshot.data ?? const <WaterPoint>[];

          // 3. EMPTY - the database has no water points at all.
          if (all.isEmpty) {
            return _StatusView(
              icon: Icons.water_drop_outlined,
              message: 'No water points yet.\nBe the first to add one!',
              actionLabel: 'Add water point',
              onAction: _openAdd,
            );
          }

          // 4. DATA - show the points from the database.
          final points = _applyFilter(all);
          return _showList ? _buildList(points) : _buildMap(points);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add',
        onPressed: _openAdd,
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Add'),
      ),
    );
  }

  Widget _filterChips() {
    return Positioned(
      top: 8,
      left: 0,
      right: 0,
      child: SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            _chip('All', null, Icons.apps),
            for (final t in WaterPointType.values) _chip(t.label, t, t.icon),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(List<WaterPoint> points) {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: const MapOptions(
            initialCenter: shahAlamCenter,
            initialZoom: 12.5,
            minZoom: 10,
            maxZoom: 18,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.clean_water_map',
              // Called when a tile cannot be downloaded (for example, when
              // the device has no internet). Shows the offline banner.
              errorTileCallback: (tile, error, stackTrace) {
                if (_tilesFailed) return;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _tilesFailed = true);
                });
              },
            ),
            MarkerLayer(
              markers: [
                if (_userLocation != null)
                  Marker(
                    point: _userLocation!,
                    width: 28,
                    height: 28,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 5),
                        ],
                      ),
                    ),
                  ),
                for (final p in points)
                  Marker(
                    point: p.location,
                    width: 48,
                    height: 48,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => _showPreview(p),
                      child: Icon(
                        Icons.location_on,
                        size: 48,
                        color: p.status == WaterStatus.working
                            ? AppTheme.primary
                            : Colors.orange,
                      ),
                    ),
                  ),
              ],
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
        _filterChips(),
        // Offline banner: shown when map tiles fail to load.
        if (_tilesFailed && !_offlineDismissed)
          Positioned(
            top: 60,
            left: 12,
            right: 12,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(12),
              color: Colors.orange.shade100,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Map tiles could not load. Check your internet '
                        'connection. Water points saved on this device are '
                        'still available.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'Dismiss',
                      onPressed: () => setState(() => _offlineDismissed = true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        // Recenter button (only exists while the map is on screen).
        Positioned(
          right: 16,
          bottom: 84,
          child: FloatingActionButton.small(
            heroTag: 'recenter',
            tooltip: 'Find my location',
            onPressed: _locating ? null : _locateMe,
            child: _locating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
          ),
        ),
        // Legend
        Positioned(
          left: 12,
          bottom: 16,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: const [
                  _LegendRow(color: AppTheme.primary, text: 'Working'),
                  SizedBox(height: 4),
                  _LegendRow(color: Colors.orange, text: 'Needs repair'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(List<WaterPoint> points) {
    return Stack(
      children: [
        if (points.isEmpty)
          // Empty again, but only because of the selected filter.
          _StatusView(
            icon: Icons.filter_alt_off_outlined,
            message: 'No ${_filter?.label ?? 'water'} points found.',
            actionLabel: 'Show all',
            onAction: () => setState(() => _filter = null),
          )
        else
          ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 60, 12, 96),
            itemCount: points.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final p = points[index];
              return Card(
                elevation: 0,
                color: Colors.white,
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.primary.withAlpha(30),
                    child: Icon(p.type.icon, color: AppTheme.primary),
                  ),
                  title: Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${p.type.label} • ${p.status.label}\n${p.address}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openDetail(p),
                ),
              );
            },
          ),
        _filterChips(),
      ],
    );
  }

  Widget _chip(String label, WaterPointType? type, IconData icon) {
    final selected = _filter == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        avatar: Icon(
          icon,
          size: 18,
          color: selected ? Colors.white : AppTheme.primary,
        ),
        label: Text(label),
        labelStyle: TextStyle(color: selected ? Colors.white : null),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppTheme.primary,
        backgroundColor: Colors.white,
        onSelected: (_) => setState(() => _filter = type),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String text;
  const _LegendRow({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_on, size: 18, color: color),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

/// Shared view for the loading, error and empty states.
class _StatusView extends StatelessWidget {
  final bool loading;
  final IconData? icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StatusView({
    this.loading = false,
    this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const CircularProgressIndicator()
            else
              Icon(icon, size: 56, color: Colors.black38),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 16),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
