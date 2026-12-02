import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// True when the user has scrolled near the bottom of a scrollable list.
///
/// Returns false when content does not scroll (`maxScrollExtent <= 0`) so a
/// short first page does not chain-load every remaining page on the UI thread.
bool shouldLoadMoreOnScroll(
  ScrollController scroll, {
  double threshold = 240,
}) {
  if (!scroll.hasClients) return false;
  final pos = scroll.position;
  if (!pos.hasContentDimensions) return false;
  final max = pos.maxScrollExtent;
  if (max <= 0) return false;
  return pos.pixels >= max - threshold;
}

/// After a page lands, load one more page only if the list still cannot scroll
/// and more rows exist — one page per frame, never a tight main-thread loop.
void scheduleFillViewportPrefetch({
  required ScrollController scroll,
  required bool Function() canPrefetch,
  required VoidCallback loadMore,
}) {
  SchedulerBinding.instance.addPostFrameCallback((_) {
    if (!canPrefetch()) return;
    if (!scroll.hasClients) return;
    if (scroll.position.maxScrollExtent > 0) return;
    loadMore();
  });
}
