// lib/widgets/view_3d.dart
//
// How space is seen, the same in every 3D view: from [elevation] above the
// x-y plane, z upwards, without perspective.

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The first view: x to the front right, y to the back right, z up.
const double kDefaultAzimuth = -0.6;
const double kDefaultElevation = 0.6;

/// How far a drag of one pixel turns.
const double _turn = 0.01;

/// Turns so that what is in front follows the finger.
double draggedAzimuth(double azimuth, Offset drag) =>
    azimuth + drag.dx * _turn;

double draggedElevation(double elevation, Offset drag) =>
    (elevation + drag.dy * _turn)
        .clamp(-math.pi / 2 + 0.01, math.pi / 2 - 0.01);

typedef Projection3D = Offset Function(double x, double y, double z);

Projection3D projection3D(
    {required double azimuth,
    required double elevation,
    required Offset center,
    required double scale}) {
  final cosA = math.cos(azimuth), sinA = math.sin(azimuth);
  final cosE = math.cos(elevation), sinE = math.sin(elevation);
  return (x, y, z) {
    final right = x * cosA - y * sinA;
    final back = x * sinA + y * cosA;
    final up = back * sinE + z * cosE;
    return Offset(center.dx + right * scale, center.dy - up * scale);
  };
}

/// Writes [name] next to the end of an axis. Colours alone do not say which
/// axis is which.
void paintAxisName(
    Canvas canvas, String name, Offset origin, Offset end, Color ink,
    [TextScaler scaler = TextScaler.noScaling]) {
  final way = end - origin;
  // Seen from its tip, an axis is a point.
  if (way.distance < 12) return;
  final text = TextPainter(
    text: TextSpan(text: name, style: TextStyle(color: ink, fontSize: 13)),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  text.paint(canvas,
      end + way / way.distance * scaler.scale(11) - Offset(text.width, text.height) / 2);
}
