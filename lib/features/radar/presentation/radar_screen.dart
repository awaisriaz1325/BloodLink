import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/location/presentation/location_sheet.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/matching/presentation/match_providers.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:bloodlink/features/radar/presentation/map_tiles.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/presentation/requester_offers_section.dart';
import 'package:bloodlink/features/responses/presentation/response_providers.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

/// Radar tab: hospitals, requests that match me, and my own position
/// (drawn only on this phone).
class RadarScreen extends ConsumerWidget {
  const RadarScreen({super.key});

  /// Roughly the middle of Rawalpindi and Islamabad.
  static const GeoCoord twinCities = GeoCoord(33.6500, 73.0700);

  static LatLng _ll(GeoCoord c) => LatLng(c.lat, c.lng);

  /// A donor's ring reaches the outer edge of their band.
  static double _ringMeters(DistanceBand band) => switch (band) {
    DistanceBand.under2 => 2000,
    DistanceBand.from2to5 => 5000,
    DistanceBand.from5to10 => 10000,
    DistanceBand.from10to20 => 20000,
    DistanceBand.over20 => 25000,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final here = ref.watch(myLocationProvider);
    final radius = ref.watch(matchRadiusKmProvider);
    final hospitals = ref.watch(hospitalCatalogProvider).value?.hospitals;
    final state = ref.watch(matchStateProvider).value;
    final matches = state?.matches ?? const [];
    final myUid = ref.watch(authStateProvider).value?.uid;

    // Requester: my open request's hospital, ringed by en-route donors.
    final myRequestId = myUid == null
        ? null
        : ref.watch(myOpenRequestIdProvider(myUid)).value;
    final myRequest = myRequestId == null
        ? null
        : ref.watch(requestProvider(myRequestId)).value;
    final myRequestAt = myRequest?.location;
    final enRoute = myRequestAt == null
        ? const <DonorResponse>[]
        : [
            for (final r
                in ref.watch(requestResponsesProvider(myRequest!.id)).value ??
                    const <DonorResponse>[])
              if (r.status == ResponseStatus.enRoute && r.liveBand != null) r,
          ];

    // Donor: where my confirmed trips are headed.
    final destinations = <GeoCoord>[
      for (final trip in ref.watch(myActiveTripsProvider))
        ?ref.watch(requestProvider(trip.requestId)).value?.location,
    ];

    // Zoom out as the radius grows so the search area roughly fits.
    final zoom = here == null
        ? 11.0
        : switch (radius) {
            <= 5 => 13.0,
            <= 10 => 12.0,
            _ => 11.0,
          };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Radar'),
        actions: [
          IconButton(
            tooltip: 'Location settings',
            icon: const Icon(Icons.my_location),
            onPressed: () => showLocationSheet(context),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Stack(
        children: [
          FlutterMap(
            // Re-centre once when a location first becomes known.
            key: ValueKey(here == null),
            options: MapOptions(
              initialCenter: _ll(here?.coord ?? twinCities),
              initialZoom: zoom,
            ),
            children: [
              ref.watch(mapTileLayerProvider),
              if (myRequestAt != null && enRoute.isNotEmpty)
                CircleLayer(
                  circles: [
                    for (final r in enRoute)
                      CircleMarker(
                        key: Key('ring-${r.donorUid}'),
                        point: _ll(myRequestAt),
                        radius: _ringMeters(r.liveBand!),
                        useRadiusInMeter: true,
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.08,
                        ),
                        borderColor: theme.colorScheme.primary,
                        borderStrokeWidth: 2,
                      ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (final h in hospitals ?? const <Hospital>[])
                    Marker(
                      key: Key('hospital-${h.id}'),
                      point: _ll(h.coord),
                      width: 28,
                      height: 28,
                      child: Tooltip(
                        message: h.name,
                        child: Icon(
                          Icons.local_hospital,
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ),
                  for (final m in matches)
                    if (m.request.location case final at?)
                      Marker(
                        key: Key('match-${m.request.id}'),
                        point: _ll(at),
                        width: 40,
                        height: 40,
                        child: GestureDetector(
                          onTap: () =>
                              context.go(AppRoutes.requestDetail(m.request.id)),
                          child: BloodGroupBadge(
                            group: m.request.bloodGroup,
                            size: 40,
                          ),
                        ),
                      ),
                  if (myRequestAt != null)
                    Marker(
                      key: const Key('my-request'),
                      point: _ll(myRequestAt),
                      width: 44,
                      height: 44,
                      child: Tooltip(
                        message: 'Your request at ${myRequest!.hospitalName}',
                        child: Icon(
                          Icons.local_hospital,
                          size: 44,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  for (final (i, at) in destinations.indexed)
                    Marker(
                      key: i == 0
                          ? const Key('trip-destination')
                          : Key('trip-destination-$i'),
                      point: _ll(at),
                      width: 44,
                      height: 44,
                      child: Tooltip(
                        message: 'Your trip',
                        child: Icon(
                          Icons.flag_circle,
                          size: 44,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  if (here != null)
                    Marker(
                      key: const Key('my-location'),
                      point: _ll(here.coord),
                      width: 20,
                      height: 20,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
              SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap contributors',
              ),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: here == null
                    ? Row(
                        children: [
                          const Expanded(
                            child: Text('Set your location to see matches'),
                          ),
                          FilledButton(
                            onPressed: () => showLocationSheet(context),
                            child: const Text('Set location'),
                          ),
                        ],
                      )
                    : Text(
                        state?.blocker == null
                            ? '${matches.length} '
                                  '${matches.length == 1 ? 'match' : 'matches'}'
                                  ' within $radius km'
                            : 'Matches are paused. See the Requests tab.',
                        style: theme.textTheme.titleSmall,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
