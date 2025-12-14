import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

/// Componente que representa la paleta del jugador en el juego Pong
class Player extends RectangleComponent with CollisionCallbacks {
  // Dimensiones de la paleta
  static const double defaultWidth = 120.0;
  static const double defaultHeight = 20.0;

  // Velocidad de movimiento (1.0 = instantáneo)
  double speed = 1.0;

  /// Constructor: inicializa la paleta con tamaño y propiedades
  Player()
    : super(size: Vector2(defaultWidth, defaultHeight), anchor: Anchor.center) {
    // Agregar hitbox de colisiones (pasivo, sin física)
    add(RectangleHitbox()..collisionType = CollisionType.passive);
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // La apariencia se establece a través de `setAppearance`.
  }

  /// Obtiene la posición Y del borde superior de la paleta
  double get topEdge => position.y - height / 2;

  /// Actualiza la apariencia de la paleta, ya sea con un color sólido o un gradiente.
  void setAppearance({List<Color>? gradientColors}) {
    if (gradientColors != null && gradientColors.isNotEmpty) {
      // Guardar colores en paint.shader de forma segura: intentar crear el
      // shader solo si el rect está disponible; si ocurre cualquier error,
      // caeremos a un color sólido del primer color.
      try {
        final rect = size.x > 0 && size.y > 0
            ? toRect()
            : Rect.fromLTWH(-width / 2, -height / 2, width, height);
        paint.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gradientColors,
        ).createShader(rect);
      } catch (_) {
        paint.shader = null;
        paint.color = gradientColors.first;
      }
    }
  }

  /// Mueve la paleta a una nueva posición X, manteniéndola dentro de los límites.
  void move(double targetX, Vector2 gameSize) {
    final minX = width / 2;
    final maxX = gameSize.x - width / 2;
    // Si la velocidad es 1, el movimiento es instantáneo.
    if (speed >= 1.0) {
      position.x = targetX.clamp(minX, maxX);
    } else {
      // Movimiento interpolado para una sensación más lenta.
      final newX = position.x + (targetX - position.x) * speed;
      position.x = newX.clamp(minX, maxX);
    }
  }
}
