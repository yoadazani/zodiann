/// Builds the `Crossing` records of a search (ZOD-CRS-003,
/// docs/superpowers/specs/2026-11-29-zod-crs-003-retrograde-mark-design.md).
library;

import '../crossing.dart';
import 'crossing_event.dart';

/// One [Crossing] for each event of [result], in the same order. The list cannot
/// be changed.
///
/// Each row takes the event's instant at full precision, its degree and its
/// retrograde mark, which is the longitude's direction: it is not read from the
/// event's segment or from a speed.
///
/// A touch and a [DegreeJump] are ordinary rows, and a row does not say which
/// it was; see [Crossing] for how they differ. Only a success is accepted, so a
/// failed search cannot become an empty or partial list here.
///
/// It keeps no state and asks the ephemeris nothing, so it can run in a
/// background isolate (ARCH-1).
List<Crossing> crossingsFrom(CrossingSearchSuccess result) =>
    List.unmodifiable([
      for (final event in result.events)
        Crossing(
          timeUtc: event.instant,
          body: result.body,
          degree: event.degree,
          retrograde: event.retrograde,
        ),
    ]);
