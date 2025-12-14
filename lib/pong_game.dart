import 'package:flame/events.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:gompong/ball.dart';
import 'package:gompong/brick.dart';
import 'package:gompong/player.dart';
import 'package:gompong/sound_manager.dart';

enum GameState { waiting, playing, levelComplete, gameOver }

class PongGame extends FlameGame
    with
        HasCollisionDetection,
        TapCallbacks,
        KeyboardHandler,
        WidgetsBindingObserver {
  GameState state = GameState.waiting;
  final Player player = Player();
  final Ball ball = Ball();
  TextComponent _scoreText = TextComponent();
  TextComponent _livesText = TextComponent();
  TextComponent _playMessageText = TextComponent();
  TextComponent _levelText = TextComponent();
  final SpriteComponent _background = SpriteComponent()..priority = -1;
  bool _isInitialized = false;
  bool _assetsReady = false; // Nueva bandera para controlar la carga de assets.

  int score = 0;
  int lives = 3;
  int level = 1;

  // --- AdMob ---
  InterstitialAd? _interstitialAd;
  bool _isInterstitialAdReady = false;

  final _interstitialAdUnitId =
      'ca-app-pub-6340567248312089/6382582695'; // ID de real para Android

  @override
  Color backgroundColor() => const Color(0xFF222222);

  // Añade este getter en PongGame
  int get actualBrickCount => children.whereType<Brick>().length;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      // Pausa el motor del juego sin cambiar el estado lógico.
      paused = true;
      SoundManager.instance.stopBackgroundMusic();
    } else if (state == AppLifecycleState.resumed) {
      SoundManager.instance.resumeBackgroundMusic();
      paused = false;
    }
  }

  @override
  Future<void> onLoad() async {
    super.onLoad();

    // 1. Inicialización síncrona de componentes
    // Esto garantiza que todos los componentes existan antes de que onGameResize se llame.
    state = GameState.waiting;
    _isInitialized = false;

    // Componentes de texto
    _scoreText = TextComponent(
      text: 'Puntos: $score',
      textRenderer: TextPaint(
        style: const TextStyle(color: Colors.white, fontSize: 20),
      ),
      anchor: Anchor.topLeft,
      position: Vector2(10, 30),
    );
    _livesText = TextComponent(
      text: 'Vidas: $lives',
      textRenderer: TextPaint(
        style: const TextStyle(color: Colors.white, fontSize: 20),
      ),
      anchor: Anchor.topCenter,
    );
    _levelText = TextComponent(
      text: 'Nivel: $level',
      textRenderer: TextPaint(
        style: const TextStyle(color: Colors.white, fontSize: 20),
      ),
      anchor: Anchor.topCenter,
    );
    _playMessageText = TextComponent(
      text: 'TOCA PARA JUGAR',
      textRenderer: TextPaint(
        style: const TextStyle(
          color: Colors.white,
          fontSize: 32,
          fontWeight: FontWeight.bold,
          shadows: [
            Shadow(
              blurRadius: 8.0,
              color: Color(0xFF00DDC2),
              offset: Offset(0, 0),
            ),
          ],
        ),
      ),
      anchor: Anchor.center,
    );

    // Componentes del juego (ya inicializados en la declaración)

    // Añadir todos los componentes síncronos
    addAll([
      _scoreText,
      _livesText,
      _levelText,
      _playMessageText,
      player,
      ball,
    ]);

    // Añade el componente de fondo (ya inicializado en la declaración).
    add(_background);

    // 2. Operaciones asíncronas (carga de assets)
    WidgetsBinding.instance.addObserver(this);

    final background = await Sprite.load('background.png');
    await SoundManager.instance.loadSounds();
    await SoundManager.instance.loadMusic();
    _background.sprite = background;

    _loadInterstitialAd();

    overlays.add('MuteButton');
    // Configura la cámara para que no se mueva.
    camera.viewfinder.anchor = Anchor.topLeft;

    // ¡Importante! Marca los assets como listos para que el juego pueda empezar.
    _onAssetsReady();

    // La inicialización principal ahora se maneja en onGameResize para asegurar que el tamaño de la pantalla esté disponible.
  }

  // Este método se llamará cuando todos los assets asíncronos estén listos.
  void _onAssetsReady() => _assetsReady = true;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // Ajusta el tamaño del fondo al tamaño de la pantalla.
    _background.size = size;

    // Asegurar que la paleta esté centrada en cada cambio de tamaño
    player.position = Vector2(size.x / 2, size.y - 50);

    // Reposiciona los textos que dependen del tamaño de la pantalla.
    _livesText.position = Vector2(size.x / 2 + 80, 30);
    _levelText.position = Vector2(size.x / 2 - 10, 30);
    _playMessageText.position = size / 2
      ..y += 80;

    // La inicialización del juego se ejecuta aquí una sola vez.
    // La inicialización del juego y la creación de ladrillos se ejecutan aquí
    // una sola vez, cuando el tamaño de la pantalla está garantizado.
    if (!_isInitialized) {
      // Llama a _resetLevel() para configurar el nivel inicial (respetando el valor de `level`).
      _resetLevel();
      _isInitialized = true;
    }

    // Si el juego está en espera, también reubica la pelota encima de la paleta
    if (state == GameState.waiting) {
      ball.position.x = player.position.x;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    // La actualización del HUD ahora se hace solo cuando los valores cambian.

    // VERIFICACIÓN SIMPLE Y DIRECTA - SOLO CONTEOS REALES
    if (state == GameState.playing && actualBrickCount <= 0) {
      debugPrint("[VICTORY UPDATE] ¡No quedan ladrillos! Ganando nivel...");
      winGame();
    }

    // Mantener el código de GameOver igual...
    if (ball.position.y > size.y && state == GameState.playing) {
      lives--;
      _livesText.text = 'Vidas: $lives'; // Actualiza solo cuando cambia
      SoundManager.instance.play(SoundEffect.gameOver);

      if (lives > 0) {
        state = GameState.waiting;
        resetBallAndPlayer();
        _playMessageText.text = 'TOCA PARA JUGAR';
      } else {
        _showInterstitialAd(
          onAdDismissed: _gameOver,
        ); // Muestra el anuncio y luego llama a _gameOver.
      }
    }
  }

  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialAdReady = true;
          debugPrint('InterstitialAd loaded.');
        },
        onAdFailedToLoad: (error) {
          debugPrint('InterstitialAd failed to load: $error');
        },
      ),
    );
  }

  void _showInterstitialAd({required void Function() onAdDismissed}) {
    if (_isInterstitialAdReady && _interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          onAdDismissed(); // Llama a la función proporcionada después de cerrar el anuncio.
          ad.dispose();
          _loadInterstitialAd(); // Carga el siguiente anuncio.
        },
      );
      _interstitialAd!.show();
    } else {
      onAdDismissed(); // Si el anuncio no está listo, ejecuta la acción directamente.
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    // La lógica de toque debe ser exclusiva. Si se maneja una superposición,
    // no se procesan otras acciones de juego en el mismo toque.
    if (overlays.isActive('YouWin')) {
      startNextLevel();
      return; // Evita que otros manejadores de toque se activen.
    } else if (overlays.isActive('GameOver')) {
      restartFromPreviousLevel(); // Vuelve al nivel anterior.
      return; // Evita que otros manejadores de toque se activen.
    }

    // Si no hay overlays activos, maneja la lógica del juego.
    switch (state) {
      case GameState.waiting:
        if (_assetsReady) {
          state = GameState.playing;
          _playMessageText.text = ''; // Oculta el texto al iniciar
          ball.launch();
        }
        break;
      case GameState.playing:
        player.move(event.localPosition.x, size);
        break;
      default: // No hacer nada en otros estados (gameOver, levelComplete).
        break;
    }
  }

  void _initializeBricks() {
    if (size.x <= 0 || size.y <= 0) {
      return;
    }

    final brickWidth = level == 1
        ? 50.0
        : 40.0; // 50 en Nivel 1, 40 a partir del Nivel 2
    const brickHeight = 25.0;
    const brickGap = 4.0;

    // Lógica dinámica para la cantidad de ladrillos por nivel.
    // Máximo 13 filas para un total de 104 ladrillos (13 * 8)
    final numRows = (5 + (level - 1)).clamp(5, 13);
    final numCols = (7 + (level - 1)).clamp(7, 8); // Máximo 8 columnas

    debugPrint("[BRICKS] Nivel $level: $numRows filas x $numCols columnas");
    // Calcula el ancho total de la pared de ladrillos
    final totalWallWidth = (numCols * brickWidth) + ((numCols - 1) * brickGap);
    // Calcula el punto de inicio X para centrar la pared
    final startX = (size.x - totalWallWidth) / 2;
    // Crear ladrillos sin preocuparse por el contador
    // Genera los ladrillos en un bucle
    for (var i = 0; i < numRows; i++) {
      for (var j = 0; j < numCols; j++) {
        final position = Vector2(
          startX + j * (brickWidth + brickGap) + brickWidth / 2,
          60.0 + i * (brickHeight + brickGap) + brickHeight / 2,
        );
        // Añade un ladrillo con un color que depende de la fila
        add(
          Brick(
            position,
            _getColorForLevel(i),
            Vector2(brickWidth, brickHeight),
          ),
        );
      }
    }

    debugPrint("[BRICKS] Nivel $level: $actualBrickCount ladrillos creados");
  }

  Color _getColorForLevel(int row) {
    final colors = [
      [const Color(0xFF82B1FF), const Color(0xFF448AFF)], // Nivel 1
      [const Color(0xFF4CAF50), const Color(0xFF81C784)], // Nivel 2,
      [const Color(0xFFFFC107), const Color(0xFFFFD54F)], // Nivel 3
      [const Color(0xFFE91E63), const Color(0xFFF06292)], // Nivel 4+
    ];
    final index = (level - 1) % colors.length;
    final palette = colors[index];
    return row.isEven ? palette[0] : palette[1];
  }

  // Renombrado para mayor claridad: actualiza la paleta, no la pelota.
  void _updatePlayerForLevel() {
    final palettes = [
      [const Color(0xFF82B1FF), const Color(0xFF448AFF)], // Nivel 1
      [const Color(0xFF4CAF50), const Color(0xFF81C784)], // Nivel 2,
      [const Color(0xFFFFC107), const Color(0xFFFFD54F)], // Nivel 3
      [const Color(0xFFE91E63), const Color(0xFFF06292)], // Nivel 4+
    ];

    final index = (level - 1) % palettes.length;
    final palette = palettes[index];
    player.setAppearance(gradientColors: palette);

    // La velocidad de la paleta aumenta ligeramente en niveles más altos para ayudar al jugador.
    player.speed = level <= 3 ? 1.0 : 1.2;
  }

  void resetBallAndPlayer() {
    ball.velocity = Vector2.zero();
    // Centrar la paleta en la parte inferior y colocar la pelota encima
    player.position = Vector2(size.x / 2, size.y - 50);
    ball.position = Vector2(
      player.position.x,
      player.topEdge - ball.radius - 2,
    ); // La configuración del estado se maneja en _resetLevel.
  }

  /// Se llama desde un ladrillo cuando es destruido.
  void onBrickDestroyed() {
    // Solo actualizar puntuación y verificar victoria
    score += 10;
    _scoreText.text = 'Puntos: $score'; // Actualiza solo cuando cambia
    debugPrint("[BRICK] Ladrillo destruido. Quedan: $actualBrickCount");

    // Verificación inmediata de victoria basada en la REALIDAD
    if (actualBrickCount <= 0 && state == GameState.playing) {
      debugPrint(
        "[VICTORY] ¡Último ladrillo destruido! Quedan: $actualBrickCount",
      );
      winGame();
    }
  }

  void startNextLevel() {
    // En lugar de iniciar el nivel directamente, mostramos un anuncio.
    // La lógica para pasar de nivel se ejecutará cuando el anuncio se cierre.
    _showInterstitialAd(onAdDismissed: _proceedToNextLevel);
  }

  /// Contiene la lógica real para pasar al siguiente nivel.
  /// Se llama después de que el anuncio intersticial se ha cerrado.
  void _proceedToNextLevel() {
    debugPrint("[TRANSITION] Procediendo al siguiente nivel desde $level.");
    // 1. Quita la pantalla de victoria.
    overlays.remove('YouWin');
    // 2. Incrementa el nivel.
    level++;
    _levelText.text = 'Nivel: $level'; // Actualiza solo cuando cambia
    // 3. Restablece las vidas.
    lives = 3;
    _livesText.text = 'Vidas: $lives'; // Actualiza solo cuando cambia
    // 4. Llama a la lógica central para construir el nuevo nivel.
    _resetLevel();
  }

  /// Se llama cuando se destruyen todos los ladrillos.
  void winGame() {
    // VERIFICACIÓN EXTRA - SOLO CONTEOS REALES
    if (actualBrickCount > 0) {
      debugPrint("[WIN BLOCKED] Aún quedan $actualBrickCount ladrillos reales");
      return;
    }

    if (state != GameState.playing) {
      debugPrint("[WIN BLOCKED] Estado incorrecto: $state");
      return;
    }

    debugPrint("[WIN CONFIRMED] ¡Nivel $level completado! No hay ladrillos.");

    state = GameState.levelComplete;
    paused = true;
    score += 100 * lives;
    _scoreText.text = 'Puntos: $score'; // Actualiza solo cuando cambia

    if (!overlays.isActive('YouWin')) {
      overlays.add('YouWin');
    }

    // REPRODUCCIÓN DE SONIDO SEGURA
    try {
      SoundManager.instance.play(SoundEffect.win);
      SoundManager.instance.stopBackgroundMusic();
    } catch (e) {
      debugPrint("Error de audio ignorado: $e");
    }
  }

  /// Método centralizado y reconstruido para configurar o reiniciar un nivel.
  /// Este es el corazón de la transición.
  void _resetLevel() {
    // PASO 1: Limpia los ladrillos del nivel anterior.
    final bricks = children.whereType<Brick>().toList();
    for (final brick in bricks) {
      brick.removeFromParent();
    }

    // PASO 2: Cambia el estado a 'waiting' INMEDIATAMENTE.
    // Esta es la clave para evitar cualquier condición de carrera.
    state = GameState.waiting;
    _playMessageText.text = 'TOCA PARA JUGAR';

    // PASO 3: Configurar las propiedades para el nuevo nivel.
    ball.speed = 225 + (level * 25.0);
    _updatePlayerForLevel();

    // PASO 4: Construir el nuevo nivel.
    _initializeBricks();

    // PASO 5: Preparar al jugador.
    resetBallAndPlayer();

    // PASO 6: Reanudar el juego.
    SoundManager.instance.playMusicForLevel(level);
    paused = false;
  }

  void resetGame() {
    // Reinicia el estado del juego a los valores iniciales.
    score = 0;
    lives = 3;
    level = 1;
    _scoreText.text = 'Puntos: $score';
    _livesText.text = 'Vidas: $lives';
    _levelText.text = 'Nivel: $level';
    _resetLevel();
  }

  void restartFromPreviousLevel() {
    overlays.remove('GameOver');
    score = 0;
    _scoreText.text = 'Puntos: $score';
    lives = 3;
    _livesText.text = 'Vidas: $lives';
    // No retrocede de nivel. Simplemente reinicia el nivel actual.
    _resetLevel();
  }

  void _gameOver() {
    state = GameState.gameOver;
    overlays.add('GameOver');
    paused = true;
    SoundManager.instance.stopBackgroundMusic();
    _isInterstitialAdReady = false; // Resetea la bandera del anuncio.
  }

  @override
  Future<void> onRemove() async {
    await SoundManager.instance.disposeAndClear();
    WidgetsBinding.instance.removeObserver(this);
    super.onRemove();
  }
}
