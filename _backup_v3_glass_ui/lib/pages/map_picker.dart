import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../maps_js.dart';
import '../theme.dart';
import '../widgets.dart';

/// Google Maps is on by default. web/index.html loads the Maps JavaScript API with the key
/// from web/maps_key.js. To turn the map off: --dart-define=MAPS_ENABLED=false
const bool mapsEnabled = bool.fromEnvironment('MAPS_ENABLED', defaultValue: true);

/// What the admin chose in the map picker.
class PickedLocation {
  const PickedLocation({required this.point, this.name, this.address});
  final LatLng point;
  final String? name;
  final String? address;

  /// Text for the event's "Address or place name" field.
  String? get label {
    final n = (name ?? '').trim();
    final a = (address ?? '').trim();
    if (n.isEmpty) return a.isEmpty ? null : a;
    if (a.isEmpty || a.toLowerCase().startsWith(n.toLowerCase())) return a.isEmpty ? n : a;
    return '$n, $a';
  }
}

/// Full-screen map: search a place, or click / drag the pin, then confirm.
Future<PickedLocation?> pickLocationOnMap(BuildContext context,
    {LatLng? initial, String? initialAddress, int radiusMeters = 100}) {
  return showDialog<PickedLocation>(
    context: context,
    builder: (c) => Dialog.fullscreen(
      child: _MapPicker(initial: initial, initialAddress: initialAddress, radiusMeters: radiusMeters),
    ),
  );
}

class _MapPicker extends StatefulWidget {
  const _MapPicker({this.initial, this.initialAddress, required this.radiusMeters});
  final LatLng? initial;
  final String? initialAddress;
  final int radiusMeters;

  @override
  State<_MapPicker> createState() => _MapPickerState();
}

class _MapPickerState extends State<_MapPicker> {
  static const _fallback = LatLng(40.758, -73.9855); // New York

  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  GoogleMapController? _map;
  Timer? _debounce;
  int _searchSeq = 0;
  int _geoSeq = 0;

  LatLng? _point;
  String? _name;
  String? _address;
  List<PlaceSuggestion> _suggestions = const [];
  bool _searching = false;
  bool _resolving = false;
  String? _searchError;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
    final a = widget.initialAddress?.trim();
    _address = a == null || a.isEmpty ? null : a;
    _searchFocus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ---- search -------------------------------------------------------------

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      setState(() {
        _suggestions = const [];
        _searching = false;
        _searchError = null;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => _runSearch(q));
  }

  Future<void> _runSearch(String q) async {
    final seq = ++_searchSeq;
    try {
      final list = await MapsSearch.suggest(q);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _suggestions = list;
        _searching = false;
        _searchError = list.isEmpty ? 'No places found' : null;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _suggestions = const [];
        _searching = false;
        _searchError = 'Search is not available. Check that "Places API (New)" is enabled for the Maps key.';
      });
    }
  }

  Future<void> _choose(PlaceSuggestion s) async {
    _searchSeq++; // ignore late results
    _searchFocus.unfocus();
    setState(() {
      _suggestions = const [];
      _searching = false;
      _searchError = null;
      _resolving = true;
      _search.text = s.main;
    });
    try {
      final d = await MapsSearch.details(s.placeId);
      if (!mounted) return;
      final p = LatLng(d.lat, d.lng);
      _geoSeq++;
      setState(() {
        _point = p;
        _name = d.name.isEmpty ? s.main : d.name;
        _address = d.address.isEmpty ? s.secondary : d.address;
        _resolving = false;
      });
      _map?.animateCamera(CameraUpdate.newLatLngZoom(p, 17));
    } catch (_) {
      if (!mounted) return;
      setState(() => _resolving = false);
      showError(context, 'Could not load that place. Try again or click on the map.');
    }
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchSeq++;
    _search.clear();
    setState(() {
      _suggestions = const [];
      _searching = false;
      _searchError = null;
    });
  }

  // ---- pin ----------------------------------------------------------------

  /// Pin moved by a click or a drag: keep the point, look up its address.
  Future<void> _placePin(LatLng p) async {
    _searchFocus.unfocus();
    final seq = ++_geoSeq;
    setState(() {
      _point = p;
      _name = null;
      _address = null;
      _resolving = true;
      _suggestions = const [];
    });
    String? a;
    try {
      a = await MapsSearch.addressAt(p.latitude, p.longitude);
    } catch (_) {
      a = null; // Geocoding API not enabled or no result: coordinates still work
    }
    if (!mounted || seq != _geoSeq) return;
    setState(() {
      _address = a;
      _resolving = false;
    });
  }

  void _confirm() {
    final p = _point;
    if (p == null) return;
    Navigator.pop(context, PickedLocation(point: p, name: _name, address: _address));
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final start = widget.initial ?? _fallback;
    final cs = Theme.of(context).colorScheme;
    final showList = _searchFocus.hasFocus && (_suggestions.isNotEmpty || _searchError != null);

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: GoogleMap(
            initialCameraPosition: CameraPosition(target: start, zoom: widget.initial == null ? 12 : 17),
            onMapCreated: (c) => _map = c,
            onTap: _placePin,
            zoomControlsEnabled: true,
            mapToolbarEnabled: false,
            markers: {
              if (_point != null)
                Marker(
                  markerId: const MarkerId('event'),
                  position: _point!,
                  draggable: true,
                  onDragEnd: _placePin,
                ),
            },
            circles: {
              if (_point != null)
                Circle(
                  circleId: const CircleId('radius'),
                  center: _point!,
                  radius: widget.radiusMeters.toDouble(),
                  strokeWidth: 2,
                  strokeColor: AppColors.violet,
                  fillColor: AppColors.violet.withValues(alpha: 0.2),
                ),
            },
          ),
        ),

        // Top: close + search with suggestions
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Material(
                  elevation: 6,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(16),
                  color: cs.surface,
                  child: Row(children: [
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        focusNode: _searchFocus,
                        autofocus: widget.initial == null,
                        onChanged: _onSearchChanged,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) {
                          if (_suggestions.isNotEmpty) _choose(_suggestions.first);
                        },
                        decoration: const InputDecoration(
                          hintText: 'Search a place or address',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                    if (_searching)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    else if (_search.text.isNotEmpty)
                      IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded), onPressed: _clearSearch)
                    else
                      const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.search_rounded)),
                  ]),
                ),
                if (showList)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Material(
                      elevation: 6,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(16),
                      color: cs.surface,
                      clipBehavior: Clip.antiAlias,
                      child: _searchError != null
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(_searchError!, style: TextStyle(color: cs.onSurfaceVariant)),
                            )
                          : ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 340),
                              child: ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                itemCount: _suggestions.length,
                                separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
                                itemBuilder: (c, i) {
                                  final s = _suggestions[i];
                                  return ListTile(
                                    leading: const Icon(Icons.place_outlined, color: AppColors.violet),
                                    title: Text(s.main, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    subtitle: s.secondary.isEmpty
                                        ? null
                                        : Text(s.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    onTap: () => _choose(s),
                                  );
                                },
                              ),
                            ),
                    ),
                  ),
              ]),
            ),
          ),
        ),

        // Bottom: chosen place + confirm
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Material(
                elevation: 8,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(20),
                color: cs.surface,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    if (_point == null)
                      Row(children: [
                        const Icon(Icons.touch_app_rounded, color: AppColors.violet),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Search above, or click on the map to drop the pin. You can drag the pin to adjust it.',
                              style: TextStyle(color: cs.onSurfaceVariant)),
                        ),
                      ])
                    else
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.location_on_rounded, color: AppColors.pink),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (_name != null && _name!.isNotEmpty)
                              Text(_name!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            if (_resolving)
                              Text('Finding the address…', style: TextStyle(color: cs.onSurfaceVariant))
                            else
                              Text(_address ?? 'Dropped pin', style: TextStyle(color: cs.onSurfaceVariant)),
                            const SizedBox(height: 4),
                            Text(
                              '${_point!.latitude.toStringAsFixed(6)}, ${_point!.longitude.toStringAsFixed(6)}  ·  radius ${widget.radiusMeters} m',
                              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                            ),
                          ]),
                        ),
                      ]),
                    const SizedBox(height: 14),
                    GradientButton(
                      label: 'Confirm location',
                      icon: Icons.check_rounded,
                      onPressed: _point == null || _resolving ? null : _confirm,
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Small read-only map with the event marker and radius.
class EventMapPreview extends StatelessWidget {
  const EventMapPreview({super.key, required this.latitude, required this.longitude, required this.radiusMeters});
  final double latitude;
  final double longitude;
  final int radiusMeters;

  @override
  Widget build(BuildContext context) {
    final p = LatLng(latitude, longitude);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 260,
        child: GoogleMap(
          initialCameraPosition: CameraPosition(target: p, zoom: 15),
          markers: {Marker(markerId: const MarkerId('event'), position: p)},
          circles: {
            Circle(
              circleId: const CircleId('radius'),
              center: p,
              radius: radiusMeters.toDouble(),
              strokeWidth: 2,
              strokeColor: AppColors.violet,
              fillColor: AppColors.violet.withValues(alpha: 0.2),
            ),
          },
        ),
      ),
    );
  }
}
