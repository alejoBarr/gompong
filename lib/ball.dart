import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:gompong/pong_game.dart';
import 'package:gompong/player.dart';
import 'package:gompong/brick.dart';
import 'package:gompong/sound_manager.dart';
import 'dart:math' as math;

/// Componente que representa la pelota en el juego Pong
class Ball extends CircleComponent
    with CollisionCallbacks, HasGameReference<PongGame> {
  // Propiedades físicas
  late Vector2 velocity;
  double _speed = 250.0;

  // Dimensiones
  static const double ballSize = 28.0;
  static const double ballMargin = 2.0;

  // Velocidad máxima para evitar que se salga de control
  static const double maxSpeed = 500.0;

  /// Constructor: inicializa la pelota
  Ball() : super(radius: ballSize / 2, anchor: Anchor.center) {
    velocity = Vector2.zero();

    // Agregar hitbox circular para colisiones
    add(CircleHitbox());
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Intentamos crear un gradiente radial; si el tamaño aún no está
    // inicializado, hacemos un fallback a un color sólido y creamos el
    // shader de forma perezosa en onGameResize.
    try {
      if (size.x > 0 && size.y > 0) {
        paint.shader = RadialGradient(
          colors: [Colors.yellow, Colors.orange, Colors.deepOrange],
        ).createShader(toRect());
      } else {
        paint.color = Colors.orange;
      }
    } catch (_) {
      paint.shader = null;
      paint.color = Colors.orange;
    }

    // Posición inicial
    position = Vector2(game.size.x / 2, game.size.y * 0.5);
    velocity = Vector2.zero();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // Reposicionar la pelota al cambiar tamaño de pantalla
    position = Vector2(size.x / 2, size.y * 0.5);
    // Si no tenemos shader (porque size no estaba listo antes), intentar
    // crearlo ahora que conocemos el tamaño real.
    try {
      paint.shader ??= RadialGradient(
        colors: [Colors.yellow, Colors.orange, Colors.deepOrange],
      ).createShader(toRect());
    } catch (_) {
      paint.shader = null;
      paint.color = Colors.orange;
    }
  }

  /// Obtiene la velocidad escalar (magnitud)
  double get speed => _speed;

  /// Establece la velocidad escalar
  set speed(double newSpeed) {
    _speed = newSpeed.clamp(0, maxSpeed);
  }

  // Los getters de bordes ahora usan `radius`
  double get leftEdge => position.x - radius;
  double get rightEdge => position.x + radius;
  double get topEdge => position.y - radius;
  double get bottomEdge => position.y + radius;

  @override
  void update(double dt) {
    super.update(dt);

    if (game.state == GameState.playing) {
      _updatePhysics(dt);
    } else if (game.state == GameState.waiting) {
      // En estado de espera, la pelota sigue a la paleta
      _stickToPaddle();
    }
  }

  /// Actualiza la física de la pelota (movimiento y colisiones)
  void _updatePhysics(double dt) {
    // Actualizar posición
    position += velocity * dt;

    // Las colisiones con los bordes de la pantalla se manejan aquí
    // para evitar que la pelota se quede "atascada" fuera de los límites.
    if (leftEdge <= 0 && velocity.x < 0) {
      velocity.x = -velocity.x;
      position.x = radius;
      SoundManager.instance.play(SoundEffect.bounce);
    }
    if (rightEdge >= game.size.x && velocity.x > 0) {
      velocity.x = -velocity.x;
      position.x = game.size.x - radius;
      SoundManager.instance.play(SoundEffect.bounce);
    }
    if (topEdge <= 0 && velocity.y < 0) {
      velocity.y = -velocity.y;
      position.y = radius;
      SoundManager.instance.play(SoundEffect.bounce);
    }
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Player) {
      _bounceOffPaddle(other);
    } else if (other is Brick) {
      // La lógica de destrucción ahora está en el componente Brick.
      // La pelota solo se encarga de rebotar.
      _bounceOff(intersectionPoints);
    }
  }

  void _bounceOff(Set<Vector2> intersectionPoints) {
    final collisionNormal = (intersectionPoints.first - position).normalized();
    velocity.reflect(collisionNormal);
  }

  /// Calcula el rebote en la paleta basado en dónde golpea
  void _bounceOffPaddle(Player player) {
    // Calcular posición relativa en la paleta (-1 a 1)
    final paddleRelativeX =
        (position.x - player.position.x) / (player.width / 2);
    final relativeXClamped = paddleRelativeX.clamp(-1.0, 1.0);

    // Calcular ángulo de rebote (más ángulo en los bordes)
    final bounceAngle = relativeXClamped * 60 * (math.pi / 180); // ±60 grados

    // Nueva velocidad: diagonal hacia arriba
    final newSpeed = velocity.length.clamp(_speed * 0.8, maxSpeed);
    velocity.x = math.sin(bounceAngle) * newSpeed;
    velocity.y = -math.cos(bounceAngle) * newSpeed;

    // Posicionar la pelota justo encima de la paleta para evitar recolisiones
    position.y = player.topEdge - radius - ballMargin; // Evita que se pegue
    SoundManager.instance.play(SoundEffect.bounce);
  }

  /// Coloca la pelota sobre la paleta (estado de espera)
  void _stickToPaddle() {
    final player = game.player;
    position.x = player.position.x;
    position.y = player.topEdge - radius - ballMargin;
  }

  /// Lanza la pelota en una dirección aleatoria
  void launch() {
    // Generar dirección aleatoria (preferentemente hacia arriba)
    // Lanzamiento consistente hacia arriba para un inicio predecible.
    velocity = Vector2(0, -1) * _speed;
  }

  /// Lanza la pelota en una dirección específica
  void launchInDirection(Vector2 direction) {
    velocity = direction.normalized() * _speed;
  }

  /// Detiene la pelota
  void stop() {
    velocity = Vector2.zero();
  }

  /// Resetea la pelota a la posición inicial
  void reset() {
    position = Vector2(game.size.x / 2, game.size.y * 0.5);
    stop();
  }
}
