// Tikrar — التكرار الدائري المتقاطع (circular cross repetition): the method of a memorising session, as the web app's
// component has it (public/tikrar.js 2.1.0, a copy of github.com/ashamsITQAN/tikrar; the method: Ahmad Shams,
// https://community.itqan.dev/d/432). No audio, no timers, nothing drawn. It answers two questions:
//   plan(units, options)       which passages are heard, in what order and how many times;
//   TikrarSession(units, …)    what the player must do next (play a passage, wait, wait for the learner, stop).
// Held to the web app's own component case by case (test/tikrar_test.dart, test/fixtures/tikrar-cases.jsonl).
import 'dart:math' as math;

/// A passage of the recitation: from [start] to [end], in thousandths of a second of its file.
class TikrarUnit {
  const TikrarUnit(this.start, this.end);
  final num start, end;
}

enum TikrarKind { plain, cumulative, linked, deep, chained }

class TikrarOptions {
  const TikrarOptions({this.talqin = 5, this.wasl = 5, this.sard = 3, this.kind = TikrarKind.linked, this.listen = false, this.gap = 1, this.speed = 1});

  /// How many times each new unit is heard alone, each joining to what came before, and the whole at the end.
  final int talqin, wasl, sard;
  final TikrarKind kind;

  /// Hearing only: no pause for the learner after a passage.
  final bool listen;

  /// The pause after each hearing, as a share of the hearing's length; nothing (null) when the learner says when to
  /// go on.
  final num? gap;
  final num speed;

  bool get manual => gap == null;
}

/// A step of the plan: units [from] to [to] heard [reps] times.
class TikrarStep {
  const TikrarStep(this.kind, this.from, this.to, this.reps, this.start, this.end);
  final String kind; // talqin, wasl, sard
  final int from, to, reps;
  final num start, end;
}

int _half(num x) => (x + .5).floor(); // to the nearest thousandth, halves upward, the same in every implementation

/// The plan: its steps in order.
List<TikrarStep> tikrarPlan(List<TikrarUnit> units, TikrarOptions o) {
  final steps = <TikrarStep>[];
  TikrarStep step(String kind, int from, int to, int reps) => TikrarStep(kind, from, to, reps, units[from].start, units[to].end);
  for (var i = 0; i < units.length; i++) {
    if (o.talqin > 0) steps.add(step('talqin', i, i, o.talqin)); // the new unit alone
    if (i > 0 && o.wasl > 0) {
      // joined to what came before: from the first unit (linked), every way back (deep), or to the unit before only (chained)
      if (o.kind == TikrarKind.linked) {
        steps.add(step('wasl', 0, i, o.wasl));
      } else if (o.kind == TikrarKind.chained) {
        steps.add(step('wasl', i - 1, i, o.wasl));
      } else if (o.kind == TikrarKind.deep) {
        for (var f = i - 1; f >= 0; f--) {
          steps.add(step('wasl', f, i, o.wasl));
        }
      }
    }
  }
  if (units.length > 1 && o.sard > 0 && o.kind != TikrarKind.plain) steps.add(step('sard', 0, units.length - 1, o.sard)); // the whole passage
  return steps;
}

/// How long one hearing of a passage lasts at the chosen speed, and the pause for the learner after it (0 when there
/// is none or the learner says when).
int heardMs(num start, num end, TikrarOptions o) => _half((end - start) / o.speed);
int gapMs(num start, num end, TikrarOptions o) => o.listen || o.manual ? 0 : _half(heardMs(start, end, o) * o.gap!);

/// The time left from a point of the plan ([stepIndex], [repsDone] hearings of it done). From the start: all of it.
int remainingMs(List<TikrarStep> steps, TikrarOptions o, [int stepIndex = 0, int repsDone = 0]) {
  var ms = 0;
  for (final (i, s) in steps.indexed) {
    if (i >= stepIndex) ms += (s.reps - (i == stepIndex ? repsDone : 0)) * (heardMs(s.start, s.end, o) + gapMs(s.start, s.end, o));
  }
  return ms;
}

enum TikrarDo { play, wait, await, done }

/// What the player does next: play a passage and then say [TikrarSession.ended]; leave the learner [ms] to recite
/// (wait) or wait until they ask to go on (await) and then say [TikrarSession.resume]; or the session is over.
class TikrarAction {
  const TikrarAction(this.type, {this.step = 0, this.rep = 0, this.start = 0, this.end = 0, this.ms = 0});
  final TikrarDo type;
  final int step, rep, ms;
  final num start, end;

  /// The one-line form of the component's shared cases.
  @override
  String toString() => switch (type) {
    TikrarDo.play => 'play:$step/$rep@$start-$end',
    TikrarDo.wait => 'wait:$ms',
    TikrarDo.await => 'await',
    TikrarDo.done => 'done',
  };
}

/// A session over a plan. It holds no clock: the app plays what it is told and reports back. A report that does not
/// fit the moment (ended during a pause, say) changes nothing and gives the same action again.
class TikrarSession {
  TikrarSession(List<TikrarUnit> units, this.options) : steps = tikrarPlan(units, options);
  final TikrarOptions options;
  final List<TikrarStep> steps;
  int step = 0, rep = 0;
  String phase = 'idle'; // idle, playing, gap, waiting, done
  TikrarAction? action;

  int get remaining => phase == 'done' ? 0 : remainingMs(steps, options, step, rep);

  TikrarAction _play() {
    if (step >= steps.length) {
      phase = 'done';
      return action = const TikrarAction(TikrarDo.done);
    }
    final s = steps[step];
    phase = 'playing';
    return action = TikrarAction(TikrarDo.play, step: step, rep: rep, start: s.start, end: s.end);
  }

  TikrarAction _advance() {
    rep += 1;
    if (rep >= steps[step].reps) {
      step += 1;
      rep = 0;
    }
    return _play();
  }

  TikrarAction start() {
    step = 0;
    rep = 0;
    return _play();
  }

  /// The passage has been played.
  TikrarAction? ended() {
    if (phase != 'playing') return action;
    final s = steps[step];
    if (options.listen) return _advance();
    if (options.manual) {
      phase = 'waiting';
      return action = TikrarAction(TikrarDo.await, step: step, rep: rep);
    }
    final ms = gapMs(s.start, s.end, options);
    if (ms <= 0) return _advance();
    phase = 'gap';
    return action = TikrarAction(TikrarDo.wait, ms: ms, step: step, rep: rep);
  }

  /// The pause is over, or the learner says go on.
  TikrarAction? resume() => phase == 'gap' || phase == 'waiting' ? _advance() : action;

  TikrarAction? goTo(int stepIndex) {
    if (steps.isEmpty || phase == 'idle' || phase == 'done') return action;
    step = math.max(0, math.min(steps.length - 1, stepIndex));
    rep = 0;
    return _play();
  }

  TikrarAction? next() => goTo(step + 1);
  TikrarAction? previous() => goTo(step - 1);
  TikrarAction? restart() => goTo(step);
}

/// Which of [segments] (in order: ayat, phrases or words) is being recited at [ms] of the audio: the one with
/// start <= ms < end, or -1.
int locate(List<TikrarUnit> segments, num ms) {
  var lo = 0, hi = segments.length - 1, at = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (segments[mid].start <= ms) {
      at = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return at >= 0 && ms < segments[at].end ? at : -1;
}

/// The one-line form of a plan in the component's shared cases.
String planText(List<TikrarStep> steps) => steps.map((s) => '${s.kind}:${s.from}-${s.to}x${s.reps}@${s.start}-${s.end}').join(';');
