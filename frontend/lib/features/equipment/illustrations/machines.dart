import 'package:flutter/material.dart';

import 'blueprint.dart';

/// The size every machine is drawn at. The painter scales it to fit.
const machineSize = Size(200, 130);

typedef MachineDrawing = void Function(Blueprint b, double turn, bool lit);

/// Horizontal end-suction centrifugal pump: motor, coupling, volute.
void drawCentrifugalPump(Blueprint b, double turn, bool lit) {
  b
    ..floor(12, 190, 118)
    ..plate(const Rect.fromLTWH(12, 108, 176, 9))
    // Motor.
    ..plate(const Rect.fromLTWH(30, 92, 16, 17))
    ..plate(const Rect.fromLTWH(68, 92, 16, 17))
    ..cylinder(const Rect.fromLTWH(10, 50, 14, 40), radius: 6, painted: true)
    ..cylinder(const Rect.fromLTWH(20, 44, 74, 52), radius: 5, painted: true)
    ..grooves(const Rect.fromLTWH(24, 47, 60, 46), 7)
    ..cylinder(const Rect.fromLTWH(40, 33, 28, 13), radius: 2)
    // Coupling guard and bearing housing.
    ..cylinder(const Rect.fromLTWH(94, 61, 18, 18))
    ..cylinder(const Rect.fromLTWH(110, 54, 12, 32))
    // Volute with its discharge branch.
    ..plate(const Rect.fromLTWH(140, 98, 26, 11))
    ..cylinder(const Rect.fromLTWH(143, 14, 24, 34), upright: true)
    ..cylinder(const Rect.fromLTWH(136, 8, 38, 8), radius: 2)
    ..disc(const Offset(152, 70), 35, painted: true)
    ..bolts(const Offset(152, 70), 29.5, 10)
    ..impeller(const Offset(152, 70), 23, turn, lit: lit);
}

/// Vertical multistage pump, the usual pressure-holding jockey pump.
void drawJockeyPump(Blueprint b, double turn, bool lit) {
  b
    ..floor(48, 152, 121)
    ..plate(const Rect.fromLTWH(66, 113, 68, 8))
    ..cylinder(const Rect.fromLTWH(30, 93, 140, 17))
    ..cylinder(const Rect.fromLTWH(24, 86, 9, 31), radius: 2)
    ..cylinder(const Rect.fromLTWH(167, 86, 9, 31), radius: 2)
    ..cylinder(const Rect.fromLTWH(78, 56, 44, 59), radius: 3, upright: true)
    ..grooves(const Rect.fromLTWH(79, 58, 42, 54), 5)
    ..impeller(const Offset(100, 86), 16, turn, lit: lit)
    ..cylinder(const Rect.fromLTWH(86, 46, 28, 11), upright: true)
    ..cylinder(const Rect.fromLTWH(76, 10, 48, 37), radius: 5, upright: true, painted: true)
    ..grooves(const Rect.fromLTWH(80, 15, 40, 29), 6, upright: true)
    ..cylinder(const Rect.fromLTWH(82, 4, 36, 8), radius: 3, upright: true, painted: true)
    ..cylinder(const Rect.fromLTWH(123, 20, 13, 17), radius: 2);
}

/// Booster set: a pressure vessel and a close-coupled pump on one frame.
void drawBoosterPump(Blueprint b, double turn, bool lit) {
  b
    ..floor(14, 188, 119)
    ..plate(const Rect.fromLTWH(14, 110, 172, 8))
    ..pipe(const [Offset(42, 98), Offset(42, 104), Offset(150, 104)], 8)
    ..pipe(const [Offset(146, 52), Offset(146, 18), Offset(184, 18)], 10)
    ..cylinder(const Rect.fromLTWH(181, 9, 7, 18), radius: 2)
    // Vessel with its gauge.
    ..cylinder(const Rect.fromLTWH(18, 20, 48, 80), radius: 22, upright: true, painted: true)
    ..grooves(const Rect.fromLTWH(19, 42, 46, 36), 1)
    ..cylinder(const Rect.fromLTWH(38, 12, 8, 10), radius: 1, upright: true)
    ..disc(const Offset(42, 9), 7)
    // Motor and pump.
    ..plate(const Rect.fromLTWH(90, 94, 14, 17))
    ..cylinder(const Rect.fromLTWH(76, 56, 50, 40), radius: 5, painted: true)
    ..grooves(const Rect.fromLTWH(80, 59, 42, 34), 5)
    ..plate(const Rect.fromLTWH(136, 98, 22, 13))
    ..disc(const Offset(147, 76), 27, painted: true)
    ..bolts(const Offset(147, 76), 22.5, 8)
    ..impeller(const Offset(147, 76), 17, turn, lit: lit);
}

/// Diesel engine: radiator, four-cylinder block, exhaust and flywheel.
void drawDieselEngine(Blueprint b, double turn, bool lit) {
  b
    ..floor(8, 194, 120)
    ..plate(const Rect.fromLTWH(8, 110, 184, 9))
    ..plate(const Rect.fromLTWH(52, 102, 16, 9))
    ..plate(const Rect.fromLTWH(116, 102, 16, 9))
    // Radiator.
    ..cylinder(const Rect.fromLTWH(12, 30, 24, 80), upright: true)
    ..grooves(const Rect.fromLTWH(14, 38, 20, 64), 11)
    ..cylinder(const Rect.fromLTWH(17, 24, 14, 7), radius: 2)
    ..pipe(const [Offset(36, 42), Offset(50, 42), Offset(50, 54)], 5)
    // Exhaust manifold and silencer.
    ..pipe(const [Offset(122, 46), Offset(122, 17), Offset(134, 17)], 7)
    ..cylinder(const Rect.fromLTWH(132, 8, 50, 18), radius: 8)
    ..pipe(const [Offset(182, 17), Offset(192, 17)], 6)
    // Block, head and rocker cover.
    ..cylinder(const Rect.fromLTWH(44, 62, 100, 42), painted: true)
    ..cylinder(const Rect.fromLTWH(48, 47, 92, 17), radius: 2)
    ..grooves(const Rect.fromLTWH(48, 47, 92, 17), 3, upright: true)
    ..cylinder(const Rect.fromLTWH(54, 36, 62, 12), radius: 4, painted: true);
  for (var i = 0; i < 4; i += 1) {
    b.cylinder(Rect.fromLTWH(54.0 + i * 22, 70, 14, 16), radius: 2);
  }
  b
    ..cylinder(const Rect.fromLTWH(74, 90, 11, 17), upright: true)
    ..disc(const Offset(44, 84), 9)
    // Flywheel.
    ..disc(const Offset(160, 78), 29, painted: true)
    ..bolts(const Offset(160, 78), 24.5, 12)
    ..impeller(const Offset(160, 78), 19, turn, lit: lit);
}
