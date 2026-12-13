import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../location/location_service.dart';

TileLayer osmTiles() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.musharaka.app',
    );

Marker pinMarker(LatLng point, {Color color = Colors.red, IconData icon = Icons.location_pin, VoidCallback? onTap}) =>
    Marker(
      point: point,
      width: 40,
      height: 40,
      alignment: Alignment.topCenter,
      child: GestureDetector(onTap: onTap, child: Icon(icon, color: color, size: 40)),
    );

/// Full-screen map: tap to choose a point, then confirm.
class LocationPickerScreen extends ConsumerStatefulWidget {
  const LocationPickerScreen({super.key, this.initial});

  final LatLng? initial;

  @override
  ConsumerState<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends ConsumerState<LocationPickerScreen> {
  final _map = MapController();
  LatLng? _picked;

  @override
  void initState() {
    super.initState();
    _picked = widget.initial;
  }

  Future<void> _useMyLocation() async {
    final here = await ref.read(locationServiceProvider).currentPosition();
    if (here == null || !mounted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر تحديد موقعك، اختره على الخريطة.')));
      }
      return;
    }
    setState(() => _picked = here);
    _map.move(here, 15);
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.initial ?? ref.watch(currentLocationProvider).valueOrNull ?? defaultLocation;
    return Scaffold(
      appBar: AppBar(title: const Text('اختر الموقع')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: start,
              initialZoom: 14,
              onTap: (_, point) => setState(() => _picked = point),
            ),
            children: [
              osmTiles(),
              if (_picked != null) MarkerLayer(markers: [pinMarker(_picked!)]),
            ],
          ),
          Positioned(
            top: 12,
            right: 12,
            left: 12,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _picked == null ? 'اضغط على الخريطة لتحديد الموقع' : 'تم تحديد الموقع، اضغط تأكيد',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'my-location',
        onPressed: _useMyLocation,
        tooltip: 'موقعي الحالي',
        child: const Icon(Icons.my_location),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: _picked == null ? null : () => Navigator.pop(context, _picked),
            child: const Text('تأكيد الموقع'),
          ),
        ),
      ),
    );
  }
}

/// Form field that shows whether a location is chosen and opens the picker.
class LocationField extends StatelessWidget {
  const LocationField({super.key, required this.value, required this.onChanged, this.label = 'الموقع', this.errorText});

  final LatLng? value;
  final ValueChanged<LatLng> onChanged;
  final String label;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked = await Navigator.of(context).push<LatLng>(
          MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: value)),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.place_outlined),
          suffixIcon: const Icon(Icons.map_outlined),
        ),
        child: Text(
          value == null
              ? 'اضغط لتحديد الموقع على الخريطة'
              : '${value!.latitude.toStringAsFixed(4)}, ${value!.longitude.toStringAsFixed(4)}',
        ),
      ),
    );
  }
}
