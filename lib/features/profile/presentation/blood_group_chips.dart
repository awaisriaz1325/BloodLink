import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:material_ui/material_ui.dart';

/// The eight blood groups as selectable chips.
class BloodGroupChips extends StatelessWidget {
  const BloodGroupChips({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final BloodGroup? selected;
  final ValueChanged<BloodGroup> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final group in BloodGroup.values)
          ChoiceChip(
            label: Text(group.label),
            selected: selected == group,
            onSelected: (_) => onSelected(group),
          ),
      ],
    );
  }
}

/// Round blood-group badge. Give it a [heroTag] to animate between screens.
class BloodGroupBadge extends StatelessWidget {
  const BloodGroupBadge({
    required this.group,
    this.size = 48,
    this.heroTag,
    super.key,
  });

  final BloodGroup group;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final badge = Semantics(
      label: 'Blood group ${group.label}',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
        child: Text(
          group.label,
          style: TextStyle(
            color: scheme.onPrimary,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.34,
          ),
        ),
      ),
    );
    return heroTag == null
        ? badge
        : Hero(
            tag: heroTag!,
            // Keeps the text styled while flying between screens.
            child: Material(type: MaterialType.transparency, child: badge),
          );
  }
}
