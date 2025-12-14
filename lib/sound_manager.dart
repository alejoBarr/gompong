import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

enum SoundEffect { bounce, brickBreak, win, gameOver }

/// SoundManager es un Singleton para gestionar todos los sonidos del juego.
///
/// Para usarlo, accede a la instancia única a través de `SoundManager.instance`.
/// Ejemplo: `SoundManager.instance.play(SoundEffect.bounce);`
///
/// Asegúrate de llamar a `loadSounds()` y `loadMusic()` una vez al inicio del juego.
class SoundManager {
  // Volúmenes por defecto
  static const double _musicVolumeDefault = 0.4;
  static const double _sfxVolumeDefault = 1.0;

  // Un mapa para mantener un reproductor de audio para cada efecto de sonido.
  final Map<SoundEffect, AudioPlayer> _singlePlayers = {};

  // Un único reproductor para la música de fondo que cambiará de fuente.
  late AudioPlayer _backgroundMusicPlayer;
  final List<AudioSource> _musicSources = [];
  bool _isMusicMuted = false;

  // Un "pool" de reproductores para el sonido de ruptura de ladrillos.
  final List<AudioPlayer> _brickBreakPlayers = [];
  int _brickBreakPlayerIndex = 0;
  static const int _brickBreakPoolSize =
      4; // Podemos tener hasta 4 sonidos de ruptura a la vez.
  int _currentMusicIndex = -1;

  // Bandera para evitar la recarga múltiple de sonidos.
  bool _soundsLoaded = false;

  // --- Implementación del Singleton ---
  // Constructor privado para evitar la creación de nuevas instancias.
  SoundManager._() {
    _backgroundMusicPlayer = AudioPlayer();
  }
  // La única instancia de SoundManager.
  static final SoundManager instance = SoundManager._();

  Future<void> loadSounds() async {
    // En entornos de desarrollo, la recarga en caliente puede dejar reproductores
    // antiguos. Liberamos todos los recursos antes de recargar para evitar
    // el error "Platform player already exists".
    await disposeAndClear();

    // Si los sonidos ya están cargados, no hacer nada.
    if (_soundsLoaded) return;
    // Carga los sonidos principales de forma segura
    await _loadAndAssignSound(SoundEffect.bounce, 'assets/audio/bounce.mp3');
    await _loadAndAssignSound(SoundEffect.win, 'assets/audio/win.mp3');
    await _loadAndAssignSound(
      SoundEffect.gameOver,
      'assets/audio/game_over.mp3',
    );

    // Ajusta el volumen por defecto para todos los efectos de sonido cargados.
    for (var player in _singlePlayers.values) {
      try {
        await player.setVolume(_sfxVolumeDefault);
      } catch (_) {}
    }

    // Carga el pool de sonidos para la ruptura de ladrillos.
    for (var i = 0; i < _brickBreakPoolSize; i++) {
      final p = await _loadSound('assets/audio/break.mp3');
      if (p == null) {
        // Si no se puede cargar, simplemente no lo añadimos al pool.
        continue;
      }
      try {
        await p.setVolume(_sfxVolumeDefault);
      } catch (_) {}
      _brickBreakPlayers.add(p);
    }

    _soundsLoaded = true;
  }

  /// Carga las pistas de música de fondo.
  Future<void> loadMusic() async {
    if (_musicSources.isNotEmpty) return; // No recargar si ya están.

    // Añade aquí las rutas a tus canciones.
    _musicSources.add(AudioSource.asset('assets/audio/background_music.mp3'));
    // Suponiendo que tienes un segundo archivo de música.
    // Si no lo tienes, el juego alternará con la misma canción.
    _musicSources.add(AudioSource.asset('assets/audio/background_music_2.mp3'));
    await _backgroundMusicPlayer.setLoopMode(LoopMode.one);
  }

  /// Reproduce la música correspondiente a un nivel.
  Future<void> playMusicForLevel(int level) async {
    if (_musicSources.isEmpty) return;

    // Selecciona la canción basándose en el nivel (ej: nivel 1 -> canción 0, nivel 2 -> canción 1, etc.)
    final newIndex = (level - 1) % _musicSources.length;

    // No reiniciar la canción si es la misma y ya está sonando.
    if (newIndex == _currentMusicIndex && _backgroundMusicPlayer.playing) {
      return;
    }
    _currentMusicIndex = newIndex;

    try {
      // VERIFICAR SI EL REPRODUCTOR ESTÁ DISPONIBLE
      await _backgroundMusicPlayer.stop();
      await _backgroundMusicPlayer.setAudioSource(_musicSources[newIndex]);
      await _backgroundMusicPlayer.play();
    } catch (e) {
      debugPrint('Error recuperable en playMusicForLevel: $e');
      // Reiniciar el reproductor en caso de error
      try {
        await _backgroundMusicPlayer.dispose();
        _backgroundMusicPlayer = AudioPlayer();
      } catch (e2) {
        debugPrint('Error crítico resetando reproductor: $e2');
      }
    }
  }

  Future<void> _loadAndAssignSound(SoundEffect effect, String assetPath) async {
    final player = await _loadSound(assetPath);
    if (player == null) return; // No se añade si es nulo.

    _singlePlayers[effect] = player;
  }

  Future<AudioPlayer?> _loadSound(String assetPath) async {
    final player = AudioPlayer();
    try {
      await player.setAsset(assetPath);
      return player;
    } catch (e) {
      debugPrint('Error al cargar el asset de sonido $assetPath: $e');
      await player.dispose(); // Liberar recursos si falla la carga
      return null; // Indicar que la carga falló
    }
  }

  Future<void> play(SoundEffect effect) async {
    try {
      if (effect == SoundEffect.brickBreak) {
        if (_brickBreakPlayers.isEmpty) return;
        final player = _brickBreakPlayers[_brickBreakPlayerIndex];
        _brickBreakPlayerIndex =
            (_brickBreakPlayerIndex + 1) % _brickBreakPlayers.length;

        // Siempre detiene, reinicia y reproduce para asegurar que el sonido se dispare.
        await player.stop();
        await player.seek(Duration.zero);
        await player.play();
      } else {
        final player = _singlePlayers[effect];
        if (player != null) {
          await player.stop();
          await player.seek(Duration.zero);
          await player.play();
        }
      }
    } catch (e) {
      debugPrint('Error ignorado en play(): $e');
      // Ignorar el error para no interrumpir el flujo del juego
    }
  }

  void stopBackgroundMusic() {
    try {
      if (_backgroundMusicPlayer.playing) {
        _backgroundMusicPlayer.stop();
      }
    } catch (e) {
      debugPrint('Error ignorado en stopBackgroundMusic(): $e');
    }
  }

  void resumeBackgroundMusic() {
    if (!_backgroundMusicPlayer.playing) {
      _backgroundMusicPlayer.play();
    }
  }

  bool toggleMute() {
    _isMusicMuted = !_isMusicMuted;
    // Solo ajustamos el volumen de la música de fondo; los efectos deben
    // seguir sonando independientemente del estado de mute. Se usa setVolume
    // sin await para no bloquear la UI.
    try {
      _backgroundMusicPlayer.setVolume(
        _isMusicMuted ? 0.0 : _musicVolumeDefault,
      );
    } catch (_) {}
    return _isMusicMuted;
  }

  /// Devuelve `true` si la música de fondo está silenciada.
  bool get isMusicMuted => _isMusicMuted;

  /// Libera todos los recursos de audio. Se llama cuando el juego se cierra.
  /// También se usa internamente para limpiar antes de una recarga completa.
  Future<void> disposeAndClear() async {
    bool isDisposing = false;

    if (!isDisposing) {
      isDisposing = true;

      try {
        for (var player in _singlePlayers.values) {
          try {
            await player.stop();
            await player.dispose();
          } catch (e) {
            debugPrint('Error disposando single player: $e');
          }
        }
        _singlePlayers.clear();

        for (var player in _brickBreakPlayers) {
          try {
            await player.stop();
            await player.dispose();
          } catch (e) {
            debugPrint('Error disposando brick break player: $e');
          }
        }
        _brickBreakPlayers.clear();

        _musicSources.clear();
        try {
          await _backgroundMusicPlayer.stop();
          await _backgroundMusicPlayer.dispose();
        } catch (e) {
          debugPrint('Error disposando background player: $e');
        }
      } catch (e) {
        debugPrint('Error general durante limpieza: $e');
      }

      _backgroundMusicPlayer = AudioPlayer();
      _soundsLoaded = false;
      _currentMusicIndex = -1;
      isDisposing = false;
    }
  }

  Future<void> dispose() async {
    await disposeAndClear();
  }
}
