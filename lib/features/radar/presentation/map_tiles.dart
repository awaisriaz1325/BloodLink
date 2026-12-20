import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// OpenStreetMap's standard tiles. Its usage policy asks for an identifying
/// user agent and visible attribution (see the Radar screen). Tests
/// replace this with an empty widget so they make no network calls.
final mapTileLayerProvider = Provider<Widget>(
  (ref) => TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.awais.bloodlink',
  ),
);
