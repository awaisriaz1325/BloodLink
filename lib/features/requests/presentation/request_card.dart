import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:material_ui/material_ui.dart';

/// Colour-coded urgency label.
class UrgencyChip extends StatelessWidget {
  const UrgencyChip({required this.urgency, super.key});

  final Urgency urgency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (urgency) {
      Urgency.critical => (scheme.errorContainer, scheme.onErrorContainer),
      Urgency.high => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      Urgency.normal => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        urgency.label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

class RequestCard extends StatelessWidget {
  const RequestCard({
    required this.request,
    required this.now,
    required this.onTap,
    this.isMine = false,
    this.band,
    super.key,
  });

  final BloodRequest request;
  final DateTime now;
  final VoidCallback onTap;
  final bool isMine;

  /// How far the hospital is from me, when my location is known.
  final DistanceBand? band;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = request;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              BloodGroupBadge(group: r.bloodGroup, heroTag: r.heroTag),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${r.units} ${r.units == 1 ? 'unit' : 'units'} needed',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.hospitalName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        UrgencyChip(urgency: r.urgency),
                        Text(
                          r.timeLeftLabel(now),
                          style: theme.textTheme.bodySmall,
                        ),
                        if (band case final band?)
                          Text(
                            band == DistanceBand.under2
                                ? 'Under 2 km away'
                                : '~${band.label} away',
                            style: theme.textTheme.bodySmall,
                          ),
                        if (r.verified)
                          Icon(
                            Icons.verified,
                            size: 16,
                            color: theme.colorScheme.primary,
                            semanticLabel: 'Verified by hospital',
                          ),
                        if (isMine)
                          Text(
                            'Your request',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
