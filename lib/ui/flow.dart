// Walking through the clean-up one step at a time, ending on the Review screen.
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'common.dart';
import 'docs.dart';
import 'grid.dart';
import 'picker.dart';
import 'review.dart';

const _order = [Kind.similar, Kind.exact, Kind.blurry, Kind.screenshots, Kind.videos, Kind.files];

void startCleaning(BuildContext context) {
  final app = AppScope.of(context);
  final steps = [
    for (final k in _order)
      if (app.count(k) > 0) k
  ];
  _go(Navigator.of(context), steps, 0, null);
}

/// One kind only, then Review (or back to where the user came from when [back] is set).
void openKind(BuildContext context, Kind kind, {bool back = false}) {
  final nav = Navigator.of(context);
  _go(nav, [kind], 0, back ? nav.pop : null);
}

void openReview(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReviewScreen()));

void _go(NavigatorState nav, List<Kind> steps, int i, VoidCallback? after) {
  if (i >= steps.length) {
    if (after != null) {
      after();
    } else {
      nav.push(MaterialPageRoute<void>(builder: (_) => const ReviewScreen()));
    }
    return;
  }
  void next() => _go(nav, steps, i + 1, after);
  final label = after != null ? 'Done' : (i == steps.length - 1 ? 'Review' : 'Next');
  nav.push(MaterialPageRoute<void>(
    builder: (_) => switch (steps[i]) {
      Kind.similar => PickerScreen(onDone: next, doneLabel: label),
      Kind.files => DocsScreen(onNext: next, nextLabel: label),
      final k => GridScreen(kind: k, onNext: next, nextLabel: label),
    },
  ));
}
