import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:motion/experiences/coin_jar/coin_world.dart';
import 'package:motion/experiences/coin_jar/rolling_number.dart';
import 'package:motion/experiences/globe/globe_projection.dart';
import 'package:motion/experiences/island_timer/order_timeline.dart';
import 'package:motion/experiences/safe_dial/dial_mechanics.dart';
import 'package:motion/experiences/sticker/peel_geometry.dart';
import 'package:motion/experiences/ticket/tear_geometry.dart';
import 'package:motion/experiences/voice_orb/voice_script.dart';

void main() {
  group('CoinWorld', () {
    CoinWorld world() => CoinWorld(left: 0, right: 240, bottom: 600, rim: 120, radius: 22);

    test('prefilled coins come to rest inside the jar', () {
      final w = world()..prefill(17);
      expect(w.coins, hasLength(17));
      for (final c in w.coins) {
        expect(c.x.isFinite && c.y.isFinite, isTrue);
        expect(c.x, inInclusiveRange(w.left + w.radius - 1, w.right - w.radius + 1));
        expect(c.y, lessThanOrEqualTo(w.bottom - w.radius + 1));
      }
    });

    test('a dropped coin lands in the jar and settles', () {
      final w = world()..prefill(10);
      final c = w.drop(x: 120, y: -300, targetX: 120, seed: 3);
      for (var i = 0; i < 60 * 6; i++) {
        w.step(1 / 60);
      }
      expect(c.x.isFinite && c.y.isFinite, isTrue);
      expect(c.inside, isTrue);
      expect(c.landed, isTrue);
      expect(c.y, greaterThan(w.rim));
      expect(w.isSettled, isTrue);
    });

    test('is deterministic for a seed', () {
      final a = world()..prefill(12, seed: 5);
      final b = world()..prefill(12, seed: 5);
      for (var i = 0; i < 12; i++) {
        expect(a.coins[i].x, b.coins[i].x);
        expect(a.coins[i].y, b.coins[i].y);
      }
    });
  });

  group('odometerPosition', () {
    test('units wheel tracks the value', () {
      expect(odometerPosition(7, 0), closeTo(7, 1e-9));
      expect(odometerPosition(12.5, 0), closeTo(2.5, 1e-9));
    });

    test('tens wheel only carries during the last unit', () {
      expect(odometerPosition(15, 1), closeTo(1, 1e-9));
      expect(odometerPosition(18.9, 1), closeTo(1, 1e-9));
      expect(odometerPosition(19.5, 1), closeTo(1.5, 1e-9));
      expect(odometerPosition(20, 1), closeTo(2, 1e-9));
    });
  });

  group('GlobeProjection', () {
    test('t = 0 is an equirectangular map of the requested width', () {
      const width = 360.0;
      final r = GlobeProjection.radiusFor(0, width, 150);
      final p = GlobeProjection(t: 0, radius: r, centerLon: 0, tilt: 0.7);
      final east = p.project(0, math.pi / 2);
      final north = p.project(math.pi / 4, 0);
      // 90° of longitude is a quarter of the map width; latitude uses the
      // same scale. Tilt has no effect on the flat map.
      expect(east.dx, closeTo(width / 4, 0.5));
      expect(east.dy, closeTo(0, 0.5));
      expect(north.dy, closeTo(-width / 8, 0.5));
    });

    test('t = 1 places every point on a sphere of the globe radius', () {
      const p = GlobeProjection(t: 1, radius: 150, centerLon: 0.4, tilt: -0.3);
      for (var la = -1.4; la <= 1.4; la += 0.35) {
        for (var lo = -3.0; lo <= 3.0; lo += 0.5) {
          final q = p.project(la, lo);
          final n = math.sqrt(q.nx * q.nx + q.ny * q.ny + q.facing * q.facing);
          expect(n, closeTo(1, 1e-9));
          expect(Offset(q.dx, q.dy).distance, lessThanOrEqualTo(150 + 1e-6));
        }
      }
      expect(p.project(0, 0.4).facing, greaterThan(0.9));
      expect(p.project(0, 0.4 + math.pi - 0.01).facing, lessThan(0));
    });

    test('land grid decodes', () {
      expect(LandDots.instance.length, greaterThan(3000));
    });
  });

  group('DialMechanics', () {
    test('numberAt and angleFor round-trip', () {
      for (var n = 0; n < DialMechanics.positions; n++) {
        expect(DialMechanics.numberAt(DialMechanics.angleFor(n, near: 7)), n);
      }
    });

    test('detent is continuous, monotonic and fixed on notches', () {
      expect(DialMechanics.detent(DialMechanics.step * 3), closeTo(DialMechanics.step * 3, 1e-12));
      var last = -double.infinity;
      for (var a = -1.0; a < 1.0; a += 0.001) {
        final d = DialMechanics.detent(a);
        expect(d, greaterThanOrEqualTo(last - 1e-12));
        last = d;
      }
    });

    test('ComboLock accepts the code in order and resets on error', () {
      final lock = ComboLock([24, 8, 61]);
      expect(lock.enter(24), ComboResult.progress);
      expect(lock.enter(9), ComboResult.wrong);
      expect(lock.entered, isEmpty);
      expect(lock.enter(24), ComboResult.progress);
      expect(lock.enter(8), ComboResult.progress);
      expect(lock.enter(61), ComboResult.unlocked);
      expect(lock.isUnlocked, isTrue);
      expect(lock.enter(1), ComboResult.ignored);
    });
  });

  group('PeelDeformer', () {
    test('the grabbed corner lands under the finger', () {
      const corner = Offset(100, 200);
      for (final finger in const [Offset(60, 150), Offset(140, 120), Offset(100, 60)]) {
        final d = PeelDeformer(corner: corner, finger: finger, perspective: 1e9);
        final v = d.deform(corner);
        expect((v.position - finger).distance, lessThan(0.5));
        expect(v.isBack, isTrue);
      }
    });

    test('points behind the fold stay flat and unlifted', () {
      final d = PeelDeformer(corner: const Offset(100, 200), finger: const Offset(100, 160), perspective: 1e9);
      final v = d.deform(const Offset(100, 20));
      expect(v.isLifted, isFalse);
      expect(v.position, const Offset(100, 20));
    });

    test('adhesive resistance damps small pulls', () {
      expect(peelResistance(const Offset(10, 0)).dx, closeTo(3, 1e-9));
      expect(peelResistance(const Offset(100, 0)).dx, greaterThan(80));
    });
  });

  group('Ticket tear', () {
    test('edge is deterministic and bounded', () {
      final a = TearEdge(width: 300, lineY: 0);
      final b = TearEdge(width: 300, lineY: 0);
      for (var x = 0.0; x <= 300; x += 1.3) {
        expect(a.offsetAt(x), b.offsetAt(x));
        expect(a.offsetAt(x).abs(), lessThanOrEqualTo(2.6 * 1.6 + 1e-9));
      }
    });

    test('tear only advances', () {
      expect(advanceTear(0.2, 150, 300), 0.5);
      expect(advanceTear(0.5, 60, 300), 0.5);
      expect(advanceTear(0.9, 900, 300), 1);
    });
  });

  group('VoiceScript', () {
    test('phases follow the script', () {
      final s = VoiceScript();
      expect(s.stateAt(-1), VoiceState.idle);
      expect(s.stateAt(1), VoiceState.listening);
      expect(s.stateAt(VoiceScript.listenDuration + 0.5), VoiceState.processing);
      expect(s.stateAt(VoiceScript.total - 0.5), VoiceState.speaking);
      expect(s.stateAt(VoiceScript.total + 1), VoiceState.idle);
    });

    test('amplitude is deterministic and normalised', () {
      final a = VoiceScript(), b = VoiceScript();
      var peak = 0.0;
      for (var t = 0.0; t < VoiceScript.total; t += 0.01) {
        final x = a.amplitudeAt(t);
        expect(x, b.amplitudeAt(t));
        expect(x, inInclusiveRange(0, 1));
        peak = math.max(peak, x);
      }
      expect(peak, greaterThan(0.3));
    });
  });

  group('OrderTimeline', () {
    const tl = OrderTimeline();

    test('phases', () {
      expect(tl.phaseAt(Duration.zero), OrderPhase.preparing);
      expect(tl.phaseAt(const Duration(seconds: 20)), OrderPhase.onTheWay);
      expect(tl.phaseAt(const Duration(seconds: 55)), OrderPhase.arriving);
      expect(tl.phaseAt(const Duration(seconds: 60)), OrderPhase.delivered);
    });

    test('countdown formatting rounds up', () {
      expect(OrderTimeline.format(const Duration(seconds: 60)), '1:00');
      expect(OrderTimeline.format(const Duration(milliseconds: 59100)), '1:00');
      expect(OrderTimeline.format(const Duration(milliseconds: 400)), '0:01');
      expect(OrderTimeline.format(Duration.zero), '0:00');
      expect(tl.remaining(const Duration(seconds: 90)), Duration.zero);
      expect(tl.progress(const Duration(seconds: 30)), 0.5);
    });
  });
}
