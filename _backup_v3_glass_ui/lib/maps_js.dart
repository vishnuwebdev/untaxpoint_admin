import 'dart:convert';
import 'dart:js_interop';

/// Bridge to the `window.utpMaps` helpers in web/index.html
/// (Google Places API (New) search + Geocoding API).

@JS('utpMaps.suggest')
external JSPromise<JSString> _suggest(JSString input);

@JS('utpMaps.details')
external JSPromise<JSString> _details(JSString placeId);

@JS('utpMaps.reverse')
external JSPromise<JSString> _reverse(JSNumber lat, JSNumber lng);

class PlaceSuggestion {
  const PlaceSuggestion({required this.placeId, required this.main, required this.secondary});
  final String placeId;
  final String main;
  final String secondary;
}

class PlaceDetails {
  const PlaceDetails({required this.name, required this.address, required this.lat, required this.lng});
  final String name;
  final String address;
  final double lat;
  final double lng;
}

class MapsSearch {
  MapsSearch._();

  /// Autocomplete suggestions for what the admin typed.
  static Future<List<PlaceSuggestion>> suggest(String input) async {
    final raw = (await _suggest(input.toJS).toDart).toDart;
    final list = jsonDecode(raw) as List;
    return [
      for (final m in list.cast<Map>())
        PlaceSuggestion(placeId: '${m['placeId']}', main: '${m['main']}', secondary: '${m['secondary'] ?? ''}'),
    ];
  }

  /// Name, address and coordinates of a chosen suggestion.
  static Future<PlaceDetails> details(String placeId) async {
    final m = jsonDecode((await _details(placeId.toJS).toDart).toDart) as Map;
    return PlaceDetails(
      name: '${m['name'] ?? ''}',
      address: '${m['address'] ?? ''}',
      lat: (m['lat'] as num).toDouble(),
      lng: (m['lng'] as num).toDouble(),
    );
  }

  /// Street address for a point on the map (null when nothing is found).
  static Future<String?> addressAt(double lat, double lng) async {
    final m = jsonDecode((await _reverse(lat.toJS, lng.toJS).toDart).toDart) as Map;
    final a = m['address'];
    return a == null || '$a'.isEmpty ? null : '$a';
  }
}
