import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:gompong/pong_game.dart';

class PlayArea extends RectangleComponent with HasGameReference<PongGame> {
  PlayArea() : super(paint: Paint()..style = PaintingStyle.stroke);

  @override
  Future<void> onLoad() async {
    super.onLoad();
    size = game.size;
    // PlayArea es solo un sensor pasivo para visualización.
    // Agregamos un hitbox pasivo para inspección visual si se necesitara.
    add(RectangleHitbox()..collisionType = CollisionType.passive);
  }
}
