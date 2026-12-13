import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';
import 'map_picker.dart';

const usTimezones = {
  'America/New_York': 'Eastern (New York)',
  'America/Chicago': 'Central (Chicago)',
  'America/Denver': 'Mountain (Denver)',
  'America/Phoenix': 'Arizona (Phoenix)',
  'America/Los_Angeles': 'Pacific (Los Angeles)',
  'America/Anchorage': 'Alaska (Anchorage)',
  'Pacific/Honolulu': 'Hawaii (Honolulu)',
  'Asia/Kolkata': 'India (Kolkata)',
  'UTC': 'UTC',
};

/// Create a new event, or edit one when [event] is given.
class EventFormPage extends StatefulWidget {
  const EventFormPage({super.key, this.event});
  final Map<String, dynamic>? event;

  @override
  State<EventFormPage> createState() => _EventFormPageState();
}

class _EventFormPageState extends State<EventFormPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _radius = TextEditingController();
  final _stay = TextEditingController();
  final _return = TextEditingController();
  final _pool = TextEditingController();
  final _winners = TextEditingController(text: '10');
  DateTime? _startsAt;
  DateTime? _endsAt;
  String _timezone = 'America/New_York';
  bool _publish = true;
  bool _busy = false;
  int? _mainFundCents;
  final List<UploadFile> _newImages = [];
  List<Map<String, dynamic>> _existingImages = [];

  bool get _editing => widget.event != null;

  /// Prize, winners and timing are locked once the event started or has entries.
  /// The location (pin + radius) can still be changed while the event is live.
  bool get _committedLocked {
    final e = widget.event;
    if (e == null) return false;
    final started = e['storedStatus'] != 'draft' && (parseDate(e['startsAt'])?.isBefore(DateTime.now()) ?? false);
    return ((e['participantsCount'] as num?) ?? 0) > 0 || started;
  }

  bool _locationChanged(double lat, double lng, int radius) {
    final e = widget.event;
    if (e == null) return false;
    return (lat - ((e['latitude'] as num?)?.toDouble() ?? 0)).abs() > 1e-7 ||
        (lng - ((e['longitude'] as num?)?.toDouble() ?? 0)).abs() > 1e-7 ||
        radius != ((e['radiusMeters'] as num?)?.toInt() ?? 0);
  }

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    if (e != null) {
      _title.text = '${e['title'] ?? ''}';
      _description.text = '${e['description'] ?? ''}';
      _address.text = '${e['address'] ?? ''}';
      _lat.text = '${e['latitude']}';
      _lng.text = '${e['longitude']}';
      _radius.text = '${e['radiusMeters']}';
      _stay.text = secondsToMinutes(e['staySeconds'] ?? 300);
      _return.text = secondsToMinutes(e['returnSeconds'] ?? 300);
      _pool.text = centsToInput(e['poolCents']);
      _winners.text = '${e['maxWinners']}';
      _startsAt = parseDate(e['startsAt']);
      _endsAt = parseDate(e['endsAt']);
      _timezone = usTimezones.containsKey(e['timezone']) ? '${e['timezone']}' : 'America/New_York';
      _existingImages = ((e['images'] as List?) ?? const []).map((i) => Map<String, dynamic>.from(i as Map)).toList();
    } else {
      final now = DateTime.now();
      _startsAt = DateTime(now.year, now.month, now.day, now.hour + 1);
      _endsAt = _startsAt!.add(const Duration(hours: 2));
      _stay.text = '5';
      _return.text = '5';
    }
    _loadDefaults();
  }

  Future<void> _loadDefaults() async {
    try {
      final d = (await api.get('/dashboard')).map;
      if (!mounted) return;
      setState(() => _mainFundCents = ((d['funds'] as Map)['mainCents'] as num).toInt());
    } catch (_) {}
    if (!_editing && api.can('settings:read')) {
      try {
        final s = (await api.get('/settings')).map;
        final v = s['values'] as Map;
        if (mounted) {
          setState(() {
            if (_radius.text.isEmpty) _radius.text = '${v['default_radius_meters']}';
            if (v['default_stay_seconds'] != null) _stay.text = secondsToMinutes(v['default_stay_seconds']);
            if (v['default_return_seconds'] != null) _return.text = secondsToMinutes(v['default_return_seconds']);
          });
        }
      } catch (_) {}
    }
  }

  int? get _poolCents {
    final v = double.tryParse(_pool.text.trim());
    return v == null ? null : (v * 100).round();
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final base = initial ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickImages() async {
    try {
      final files = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 85);
      final picked = <UploadFile>[];
      for (final f in files) {
        final bytes = await f.readAsBytes();
        final mime = f.mimeType ?? _mimeFromName(f.name);
        if (bytes.length > 5 * 1024 * 1024) {
          if (mounted) showError(context, '${f.name} is larger than 5 MB');
          continue;
        }
        picked.add(UploadFile(f.name, bytes, mime));
      }
      if (_editing) {
        await _uploadImages(picked);
      } else {
        setState(() => _newImages.addAll(picked));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  String _mimeFromName(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _uploadImages(List<UploadFile> files) async {
    if (files.isEmpty) return;
    final res = await api.uploadImages('${widget.event!['id']}', files);
    setState(() => _existingImages = res.list);
  }

  Future<void> _deleteImage(Map<String, dynamic> img) async {
    try {
      await api.delete('/events/${widget.event!['id']}/images/${img['id']}');
      setState(() => _existingImages.removeWhere((i) => i['id'] == img['id']));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _openMap() async {
    final lat = double.tryParse(_lat.text);
    final lng = double.tryParse(_lng.text);
    final picked = await pickLocationOnMap(
      context,
      initial: lat != null && lng != null ? LatLng(lat, lng) : null,
      initialAddress: _address.text,
      radiusMeters: int.tryParse(_radius.text) ?? 100,
    );
    if (picked != null) {
      setState(() {
        _lat.text = picked.point.latitude.toStringAsFixed(7);
        _lng.text = picked.point.longitude.toStringAsFixed(7);
        _radius.text = '${picked.radiusMeters}';
        final label = picked.label;
        if (label != null) _address.text = label.length > 400 ? label.substring(0, 400) : label;
      });
    }
  }

  /// Clickable field that opens the map picker and shows the chosen place.
  Widget _locationField(ColorScheme cs) {
    final lat = double.tryParse(_lat.text);
    final lng = double.tryParse(_lng.text);
    final name = _address.text.trim();
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _openMap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Location *',
          prefixIcon: const Icon(Icons.location_on_rounded, color: AppColors.pink),
          suffixIcon: const Icon(Icons.map_rounded),
        ),
        child: lat != null && lng != null
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name.isEmpty ? 'Pinned location' : name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}'
                    '${int.tryParse(_radius.text) != null ? '  ·  radius ${_radius.text} m' : ''}',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
              ])
            : Text('Choose location on the map', style: TextStyle(color: cs.onSurfaceVariant)),
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_startsAt == null || _endsAt == null) {
      showError(context, 'Choose the start and end time');
      return;
    }
    if (!_endsAt!.isAfter(_startsAt!)) {
      showError(context, 'The end time must be after the start time');
      return;
    }
    final lat = double.parse(_lat.text.trim());
    final lng = double.parse(_lng.text.trim());
    final radius = int.parse(_radius.text.trim());
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'address': _address.text.trim().isEmpty ? null : _address.text.trim(),
      'latitude': lat,
      'longitude': lng,
      'radiusMeters': radius,
      'staySeconds': minutesToSeconds(_stay.text),
      'returnSeconds': minutesToSeconds(_return.text),
    };
    // Live event: confirm before moving the location.
    if (_committedLocked && _locationChanged(lat, lng, radius)) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Change location of a live event?'),
          content: const Text('Entries already accepted stay valid. New entries will be checked against the new location and radius. '
              'Members see the new location the next time the event loads.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Change location')),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    if (!_committedLocked) {
      body.addAll({
        'poolAmount': _pool.text.trim(),
        'maxWinners': int.parse(_winners.text.trim()),
        'startsAt': _startsAt!.toUtc().toIso8601String(),
        'endsAt': _endsAt!.toUtc().toIso8601String(),
        'timezone': _timezone,
      });
    }
    setState(() => _busy = true);
    try {
      if (_editing) {
        await api.patch('/events/${widget.event!['id']}', body);
        if (mounted) showOk(context, 'Event updated');
      } else {
        body['publish'] = _publish;
        final ev = (await api.post('/events', body)).map;
        if (_newImages.isNotEmpty) {
          try {
            await api.uploadImages('${ev['id']}', _newImages);
          } catch (e) {
            if (mounted) showError(context, 'Event created, but the images could not be uploaded: $e');
          }
        }
        if (mounted) showOk(context, _publish ? 'Event created and published' : 'Event saved as a draft');
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = _committedLocked;
    final pool = _poolCents;
    final winners = int.tryParse(_winners.text) ?? 0;
    final perWinner = pool != null && winners > 0 ? pool ~/ winners : null;

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit event' : 'New event')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 40), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (locked)
                  GlassCard(
                    color: cs.secondaryContainer,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('This event has started or already has entries, so its prize, winners and timing are locked. '
                          'You can still change the location, entry radius, title, description, address and images.'),
                    ),
                  ),
                SectionCard(
                  title: 'Details',
                  child: Column(children: [
                    TextFormField(
                      controller: _title,
                      decoration: const InputDecoration(labelText: 'Event name *'),
                      maxLength: 200,
                      validator: (v) => v == null || v.trim().isEmpty ? 'Enter a name' : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(controller: _description, decoration: const InputDecoration(labelText: 'Description'), maxLines: 4, maxLength: 5000),
                  ]),
                ),
                SectionCard(
                  title: 'Pictures',
                  trailing: TextButton.icon(onPressed: _busy ? null : _pickImages, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('Add pictures')),
                  child: _imagesStrip(),
                ),
                SectionCard(
                  title: 'Location',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (mapsEnabled) ...[
                      _locationField(cs),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _address,
                      decoration: const InputDecoration(labelText: 'Address or place name', helperText: 'Filled from the map; you can edit it'),
                      maxLength: 400,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      _num(_lat, 'Latitude *', decimal: true, validator: (v) {
                        final n = double.tryParse(v ?? '');
                        return n == null || n < -90 || n > 90 ? 'Between -90 and 90' : null;
                      }),
                      _num(_lng, 'Longitude *', decimal: true, validator: (v) {
                        final n = double.tryParse(v ?? '');
                        return n == null || n < -180 || n > 180 ? 'Between -180 and 180' : null;
                      }),
                      _num(_radius, 'Entry radius (meters) *', validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 1 || n > 100000 ? 'Between 1 and 100000' : null;
                      }),
                    ]),
                    if (!mapsEnabled)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text('Tip: copy coordinates from Google Maps (right-click a place). Map picking turns on once a Maps API key is set up.',
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                      ),
                  ]),
                ),
                SectionCard(
                  title: 'Stay to enter',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      _num(_stay, 'Stay time (minutes) *', decimal: true, validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        return n == null || n < 0 || n > 1440 ? 'Between 0 and 1440' : null;
                      }),
                      _num(_return, 'Time to come back (minutes) *', decimal: true, validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        return n == null || n * 60 < 10 || n > 120 ? 'Between 0.2 and 120' : null;
                      }),
                    ]),
                    const SizedBox(height: 8),
                    Text('Members must keep the app open and stay inside the radius for the stay time before their entry and winner slot count. '
                        'If they leave, they have the "come back" time to return, or the entry fails and they cannot try this event again. '
                        'Use 0 for instant entry. Changes apply to new check-ins only.',
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                  ]),
                ),
                SectionCard(
                  title: 'Prize',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      _num(_pool, 'Total prize pool (USD) *', enabled: !locked, decimal: true, prefix: '\$ ', validator: (v) {
                        final n = double.tryParse(v ?? '');
                        if (n == null || n <= 0) return 'Enter an amount';
                        if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(v!.trim())) return 'At most 2 decimals';
                        return null;
                      }),
                      _num(_winners, 'Number of winners *', enabled: !locked, validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 1 ? 'At least 1' : null;
                      }),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (perWinner != null) 'If all $winners slots fill, each winner gets about ${money(perWinner)}. With fewer winners, the whole pool is shared among them. With none, it returns to the main fund.',
                        if (_mainFundCents != null && !_editing) 'Main fund available: ${money(_mainFundCents)}.',
                      ].join(' '),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                  ]),
                ),
                SectionCard(
                  title: 'Entry window',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      _dateButton('Starts', _startsAt, locked ? null : () async {
                        final d = await _pickDateTime(_startsAt);
                        if (d != null) setState(() => _startsAt = d);
                      }),
                      _dateButton('Ends', _endsAt, locked ? null : () async {
                        final d = await _pickDateTime(_endsAt ?? _startsAt);
                        if (d != null) setState(() => _endsAt = d);
                      }),
                      SizedBox(
                        width: 260,
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Event timezone', isDense: true),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isDense: true,
                              isExpanded: true,
                              value: _timezone,
                              items: usTimezones.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                              onChanged: locked ? null : (v) => setState(() => _timezone = v ?? _timezone),
                            ),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text('Times are entered in your computer\'s local time. Members can only enter between the start and end time; '
                        'winners are paid automatically right after the end time.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                  ]),
                ),
                if (!_editing)
                  SwitchListTile(
                    value: _publish,
                    onChanged: (v) => setState(() => _publish = v),
                    title: const Text('Publish now'),
                    subtitle: const Text('Off = save as a draft that members cannot see yet. The prize pool is reserved either way.'),
                  ),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  GradientButton(
                    onPressed: _save,
                    busy: _busy,
                    icon: _editing ? Icons.check_rounded : (_publish ? Icons.rocket_launch_rounded : Icons.save_outlined),
                    label: _editing ? 'Save changes' : (_publish ? 'Create and publish' : 'Save draft'),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _num(TextEditingController c, String label,
      {bool enabled = true, bool decimal = false, String? prefix, String? Function(String?)? validator}) {
    return SizedBox(
      width: 260,
      child: TextFormField(
        controller: c,
        enabled: enabled,
        decoration: InputDecoration(labelText: label, prefixText: prefix),
        keyboardType: TextInputType.numberWithOptions(decimal: decimal, signed: decimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[-0-9.]' : r'[0-9]'))],
        validator: enabled ? validator : null,
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Widget _dateButton(String label, DateTime? value, VoidCallback? onTap) {
    return SizedBox(
      width: 260,
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, isDense: true, enabled: onTap != null, suffixIcon: const Icon(Icons.calendar_month_outlined)),
          child: Text(value == null ? 'Choose…' : dateTime(value)),
        ),
      ),
    );
  }

  Widget _imagesStrip() {
    final tiles = <Widget>[
      for (final img in _existingImages)
        _thumb(Image.network('${img['url']}', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
            onRemove: () => _deleteImage(img)),
      for (final f in _newImages)
        _thumb(Image.memory(f.bytes, fit: BoxFit.cover), onRemove: () => setState(() => _newImages.remove(f))),
    ];
    if (tiles.isEmpty) return const EmptyState('No pictures yet. JPEG, PNG or WebP, up to 5 MB each, 10 per event.', icon: Icons.photo_library_outlined);
    return Wrap(spacing: 8, runSpacing: 8, children: tiles);
  }

  Widget _thumb(Widget image, {required VoidCallback onRemove}) {
    return Stack(children: [
      ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 120, height: 90, child: image)),
      Positioned(
        top: 2,
        right: 2,
        child: IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          iconSize: 16,
          tooltip: 'Remove',
          onPressed: onRemove,
          icon: const Icon(Icons.close),
        ),
      ),
    ]);
  }
}
