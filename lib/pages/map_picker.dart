import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../maps_js.dart';
import '../theme.dart';
import '../widgets.dart';

/// Google Maps is on by default. web/index.html loads the Maps JavaScript API with the key
/// from web/maps_key.js. To turn the map off: --dart-define=MAPS_ENABLED=false
const bool mapsEnabled = bool.fromEnvironment('MAPS_ENABLED', defaultValue: true);

/// Radius limits (the API accepts 1–100000 m). The slider covers the common range;
/// larger values can be typed in the box next to it.
const int _minRadius = 1;
const int _maxRadius = 100000;
const double _sliderMin = 10;
const double _sliderMax = 5000;

/// What the admin chose in the map picker.
class PickedLocation {
  const PickedLocation({required this.point, required this.radiusMeters, this.name, this.address});
  final LatLng point;
  final int radiusMeters;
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

/// Full-screen map: search a place, or click / drag the pin, set the radius, then confirm.
/// Returns null when the admin goes back without confirming.
Future<PickedLocation?> pickLocationOnMap(BuildContext context,
    {LatLng? initial, String? initialAddress, int radiusMeters = 100}) {
  return showDialog<PickedLocation>(
    context: context,
    barrierDismissible: false,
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
  final _radiusCtrl = TextEditingController();
  final _radiusFocus = FocusNode();
  GoogleMapController? _map;
  Timer? _debounce;
  int _searchSeq = 0;
  int _geoSeq = 0;

  LatLng? _point;
  late int _radius;
  String? _name;
  String? _address;
  MapType _mapType = MapType.normal;
  List<PlaceSuggestion> _suggestions = const [];
  bool _searching = false;
  bool _resolving = false;
  bool _leaving = false;
  String? _searchError;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
    _radius = widget.radiusMeters.clamp(_minRadius, _maxRadius);
    _radiusCtrl.text = '$_radius';
    final a = widget.initialAddress?.trim();
    _address = a == null || a.isEmpty ? null : a;
    _searchFocus.addListener(() {
      if (mounted) setState(() {});
    });
    _radiusFocus.addListener(() {
      // Leaving the box: show the value actually in use.
      if (!_radiusFocus.hasFocus && mounted) setState(() => _radiusCtrl.text = '$_radius');
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _radiusCtrl.dispose();
    _radiusFocus.dispose();
    super.dispose();
  }

  // ---- leaving --------------------------------------------------------------

  /// True when the pin or radius differs from what the form had when the map opened.
  bool get _changed => _point != widget.initial || _radius != widget.radiusMeters;

  /// Back button, Escape key and browser back all come here.
  Future<void> _onBack() async {
    if (_leaving) return;
    // Nothing chosen yet, or the admin changed something: ask first.
    // A location that was already set and left as it was: just go back.
    final noLocation = widget.initial == null;
    if (!noLocation && !_changed) {
      Navigator.pop(context);
      return;
    }
    _leaving = true;
    final leave = await _askToLeave(
      title: noLocation ? 'Leave without a location?' : 'Discard location changes?',
      message: noLocation
          ? (_point == null
              ? 'You have not selected a location yet. If you go back now, the event will still need a location before it can be saved.'
              : 'You placed a pin but did not confirm it. If you go back now, this location will not be used.')
          : 'You changed the pin or the radius but did not confirm. If you go back now, the event keeps its previous location and radius.',
      stayLabel: noLocation ? 'Stay and select' : 'Keep editing',
      leaveLabel: noLocation ? 'Go back' : 'Discard changes',
    );
    _leaving = false;
    if (leave && mounted) Navigator.pop(context);
  }

  Future<bool> _askToLeave(
      {required String title, required String message, required String stayLabel, required String leaveLabel}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: AppColors.ink.withValues(alpha: 0.4),
      // The interceptor covers the whole screen so clicks around the dialog
      // do not fall through to the map underneath (web only issue).
      builder: (c) => PointerInterceptor(
        child: SizedBox.expand(
          child: Center(
            child: AlertDialog(
              icon: GradientIcon(Icons.warning_amber_rounded, colors: AppGradients.ruby, size: 44),
              title: Text(title, textAlign: TextAlign.center),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(message, textAlign: TextAlign.center),
              ),
              actionsAlignment: MainAxisAlignment.center,
              actions: [
                OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(stayLabel)),
                GradientButton(label: leaveLabel, colors: AppGradients.ruby, onPressed: () => Navigator.pop(c, true)),
              ],
            ),
          ),
        ),
      ),
    );
    return result ?? false;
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
      _fitRadius();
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
    _radiusFocus.unfocus();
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

  // ---- radius -------------------------------------------------------------

  void _setRadius(int r) {
    final v = r.clamp(_minRadius, _maxRadius);
    if (v == _radius) return;
    setState(() {
      _radius = v;
      if (!_radiusFocus.hasFocus) _radiusCtrl.text = '$v';
    });
  }

  void _onRadiusTyped(String text) {
    final n = int.tryParse(text.trim());
    if (n != null && n >= _minRadius) _setRadius(n);
  }

  /// Move the camera so the whole radius circle is visible.
  void _fitRadius() {
    final p = _point;
    final map = _map;
    if (p == null || map == null) return;
    final dLat = _radius / 111320.0;
    final dLng = _radius / (111320.0 * math.max(math.cos(p.latitude * math.pi / 180), 0.01));
    map.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(p.latitude - dLat, p.longitude - dLng),
        northeast: LatLng(p.latitude + dLat, p.longitude + dLng),
      ),
      70,
    ));
  }

  String _radiusText(int m) => m >= 1000 ? '${(m / 1000).toStringAsFixed(m % 1000 == 0 ? 0 : 1)} km' : '$m m';

  void _confirm() {
    final p = _point;
    if (p == null) return;
    Navigator.pop(context, PickedLocation(point: p, radiusMeters: _radius, name: _name, address: _address));
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final start = widget.initial ?? _fallback;
    final cs = Theme.of(context).colorScheme;
    final showList = _searchFocus.hasFocus && (_suggestions.isNotEmpty || _searchError != null);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: Stack(children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: start, zoom: widget.initial == null ? 12 : 16),
              onMapCreated: (c) {
                _map = c;
                // Editing: frame the saved location together with its radius.
                if (widget.initial != null) Future.delayed(const Duration(milliseconds: 300), _fitRadius);
              },
              onTap: _placePin,
              mapType: _mapType,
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
                    radius: _radius.toDouble(),
                    strokeWidth: 2,
                    strokeColor: AppColors.violet,
                    fillColor: AppColors.violet.withValues(alpha: 0.2),
                  ),
              },
            ),
          ),

          // Right side: compact map / satellite / hybrid / terrain switch. Placed before the
          // search box in the stack so the suggestion list draws over it on narrow screens.
          Positioned(
            top: 68,
            right: 12,
            child: PointerInterceptor(child: _mapTypePicker(cs)),
          ),

          // Top: back + search with suggestions
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                // On web the map is an HTML element under the Flutter canvas: without the
                // interceptor a click on these cards also reaches the map and drops the pin there.
                // TextFieldTapRegion keeps the search box focused while a suggestion is clicked,
                // so the list does not vanish before the click lands on it.
                child: PointerInterceptor(
                  child: TextFieldTapRegion(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      _searchBar(cs),
                      if (showList) _suggestionList(cs),
                    ]),
                  ),
                ),
              ),
            ),
          ),

          // Bottom-left: small card with the place and the radius.
          Positioned(
            left: 12,
            bottom: 12,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.min(400, MediaQuery.sizeOf(context).width - 180)),
              child: PointerInterceptor(child: _placeCard(cs)),
            ),
          ),

          // Bottom-right: Confirm on its own, left of Google's zoom buttons.
          Positioned(
            right: 60,
            bottom: 16,
            child: PointerInterceptor(
              child: Material(
                elevation: 6,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(12),
                color: Colors.transparent,
                child: GradientButton(
                  label: widget.initial == null ? 'Confirm location' : 'Update location',
                  icon: Icons.check_rounded,
                  onPressed: _point == null || _resolving ? null : _confirm,
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _searchBar(ColorScheme cs) {
    return Material(
      elevation: 4,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(12),
      color: cs.surface,
      child: SizedBox(
        height: 46,
        child: Row(children: [
          TextButton.icon(
            onPressed: _onBack,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 46),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            label: const Text('Back'),
          ),
          Container(width: 1, height: 24, color: AppColors.line),
          const SizedBox(width: 10),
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
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Search a place or address',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (_searching)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_search.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: _clearSearch,
            )
          else
            const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.search_rounded, size: 20)),
        ]),
      ),
    );
  }

  Widget _suggestionList(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        elevation: 4,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(12),
        color: cs.surface,
        clipBehavior: Clip.antiAlias,
        child: _searchError != null
            ? Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_searchError!, style: TextStyle(color: cs.onSurfaceVariant)),
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 48),
                  itemBuilder: (c, i) {
                    final s = _suggestions[i];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(Icons.place_outlined, color: AppColors.violet, size: 20),
                      title: Text(s.main, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: s.secondary.isEmpty ? null : Text(s.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _choose(s),
                    );
                  },
                ),
              ),
      ),
    );
  }

  /// Icon-only switch, one small square per view (label in the tooltip).
  Widget _mapTypePicker(ColorScheme cs) {
    const types = [
      (MapType.normal, Icons.map_outlined, 'Map'),
      (MapType.satellite, Icons.satellite_alt_outlined, 'Satellite'),
      (MapType.hybrid, Icons.layers_outlined, 'Hybrid (satellite + labels)'),
      (MapType.terrain, Icons.terrain_outlined, 'Terrain'),
    ];
    return Material(
      elevation: 4,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(10),
      color: cs.surface,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (type, icon, label) in types)
            Tooltip(
              message: label,
              preferBelow: false,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _mapType = type),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _mapType == type ? AppColors.violet.withValues(alpha: 0.12) : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: _mapType == type ? AppColors.violet : cs.onSurfaceVariant),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  /// Compact card: one line for the place, one line for the radius.
  Widget _placeCard(ColorScheme cs) {
    final p = _point;
    final String line;
    if (p == null) {
      line = 'Search, or click the map to drop the pin';
    } else if (_resolving) {
      line = 'Finding the address…';
    } else {
      final n = (_name ?? '').trim();
      final a = (_address ?? '').trim();
      line = n.isNotEmpty ? n : (a.isNotEmpty ? a : '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}');
    }
    final sliderValue = _radius.toDouble().clamp(_sliderMin, _sliderMax);
    return Material(
      elevation: 6,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(12),
      color: cs.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Tooltip(
            message: p == null
                ? 'You can drag the pin to adjust it'
                : [
                    if ((_address ?? '').isNotEmpty) _address!,
                    '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}',
                  ].join('\n'),
            child: Row(children: [
              Icon(p == null ? Icons.touch_app_rounded : Icons.location_on_rounded,
                  size: 16, color: p == null ? AppColors.violet : AppColors.pink),
              const SizedBox(width: 6),
              Expanded(
                child: Text(line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: p == null ? FontWeight.w500 : FontWeight.w600)),
              ),
            ]),
          ),
          SizedBox(
            height: 32,
            child: Row(children: [
              const Icon(Icons.radar_rounded, color: AppColors.violet, size: 16),
              const SizedBox(width: 6),
              Text('Radius', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                  ),
                  child: Slider(
                    min: _sliderMin,
                    max: _sliderMax,
                    divisions: ((_sliderMax - _sliderMin) / 10).round(),
                    value: sliderValue,
                    label: _radiusText(_radius),
                    onChanged: (v) => _setRadius((v / 10).round() * 10),
                    onChangeEnd: (_) => _fitRadius(),
                  ),
                ),
              ),
              Tooltip(
                message: 'Type any value from 1 to 100000 m',
                child: SizedBox(
                  width: 74,
                  height: 28,
                  child: TextField(
                    controller: _radiusCtrl,
                    focusNode: _radiusFocus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    onChanged: _onRadiusTyped,
                    onSubmitted: (_) {
                      _radiusFocus.unfocus();
                      _fitRadius();
                    },
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      suffixText: 'm',
                      suffixStyle: TextStyle(fontSize: 12),
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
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
