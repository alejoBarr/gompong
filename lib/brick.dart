import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';
import 'package:flutter/painting.dart';
import 'package:gompong/ball.dart';
import 'package:gompong/pong_game.dart';
import 'package:gompong/sound_manager.dart';

class Brick extends RectangleComponent
    with CollisionCallbacks, HasGameReference<PongGame> {
  bool _isDestroyed = false;

  Brick(Vector2 position, Color color, Vector2 size)
    : super(
        position: position,
        size: size,
        anchor: Anchor.center,
        paint: Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      ) {
    // Hitbox pasivo para detección de colisiones solo
    add(RectangleHitbox());
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    if (other is Ball && !_isDestroyed) {
      _isDestroyed = true; // Prevenir múltiples destrucciones

      // PRIMERO remover
      removeFromParent();

      // LUEGO notificar
      game.onBrickDestroyed();

      SoundManager.instance.play(SoundEffect.brickBreak);

      // Añade un efecto de vibración suave a la cámara
      game.camera.viewfinder.add(
        MoveEffect.by(Vector2(4, 4), SineEffectController(period: 0.1)),
      );
    }
    super.onCollisionStart(intersectionPoints, other);
  }
}
