import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Google Maps is enabled when the app is started with --dart-define=MAPS_ENABLED=true
/// and web/index.html loads the Maps JavaScript API with your key.
const bool mapsEnabled = bool.fromEnvironment('MAPS_ENABLED');

/// Full-screen dialog to choose a point on Google Maps. Returns the chosen LatLng.
Future<LatLng?> pickLocationOnMap(BuildContext context, {LatLng? initial, int radiusMeters = 100}) {
  return showDialog<LatLng>(
    context: context,
    builder: (c) => Dialog.fullscreen(child: _MapPicker(initial: initial, radiusMeters: radiusMeters)),
  );
}

class _MapPicker extends StatefulWidget {
  const _MapPicker({this.initial, required this.radiusMeters});
  final LatLng? initial;
  final int radiusMeters;

  @override
  State<_MapPicker> createState() => _MapPickerState();
}

class _MapPickerState extends State<_MapPicker> {
  LatLng? _point;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.initial ?? const LatLng(40.758, -73.9855); // New York
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose the event location'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _point == null ? null : () => Navigator.pop(context, _point),
              child: const Text('Use this location'),
            ),
          ),
        ],
      ),
      body: Stack(children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(target: start, zoom: widget.initial == null ? 11 : 16),
          onTap: (p) => setState(() => _point = p),
          markers: {if (_point != null) Marker(markerId: const MarkerId('event'), position: _point!)},
          circles: {
            if (_point != null)
              Circle(
                circleId: const CircleId('radius'),
                center: _point!,
                radius: widget.radiusMeters.toDouble(),
                strokeWidth: 2,
                strokeColor: const Color(0xFF0F766E),
                fillColor: const Color(0x330F766E),
              ),
          },
        ),
        Positioned(
          left: 16,
          bottom: 24,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_point == null
                  ? 'Click on the map to place the event'
                  : 'Lat ${_point!.latitude.toStringAsFixed(6)}, Lng ${_point!.longitude.toStringAsFixed(6)} · radius ${widget.radiusMeters} m'),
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
              strokeColor: const Color(0xFF0F766E),
              fillColor: const Color(0x330F766E),
            ),
          },
        ),
      ),
    );
  }
}
