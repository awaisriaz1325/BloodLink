import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/matching/domain/matcher.dart';
import 'package:bloodlink/features/matching/presentation/match_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shows an in-app alert when a new match appears while the app is open.
///
/// Only a change between two loaded results counts: the first load, a
/// radius change or a location change sets a new baseline silently.
class NewMatchListener extends ConsumerStatefulWidget {
  const NewMatchListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<NewMatchListener> createState() => _NewMatchListenerState();
}

class _NewMatchListenerState extends ConsumerState<NewMatchListener> {
  Set<String>? _seen;

  void _onChange(AsyncValue<MatchState>? before, AsyncValue<MatchState> after) {
    final next = after.value;
    if (after is! AsyncData<MatchState> ||
        next == null ||
        next.blocker != null) {
      _seen = null;
      return;
    }
    final ids = {for (final m in next.matches) m.request.id};
    final seen = _seen;
    _seen = ids;
    if (seen == null || before is! AsyncData<MatchState>) return;
    final fresh = [
      for (final m in next.matches)
        if (!seen.contains(m.request.id)) m,
    ];
    if (fresh.isNotEmpty) _alert(fresh.first);
  }

  void _alert(Match m) {
    final r = m.request;
    final router = GoRouter.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'New ${r.bloodGroup.label} request · ${m.band.label} · '
            '${r.hospitalName}',
          ),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'View',
            onPressed: () => router.go(AppRoutes.requestDetail(r.id)),
          ),
        ),
      );
  }

  @override
  void initState() {
    super.initState();
    final initial = ref.read(matchStateProvider);
    if (initial case AsyncData(:final value) when value.blocker == null) {
      _seen = {for (final m in value.matches) m.request.id};
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(matchStateProvider, _onChange);
    return widget.child;
  }
}
