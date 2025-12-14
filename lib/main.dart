import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:gompong/pong_game.dart';
import 'package:gompong/banner_ad_widget.dart';
import 'package:gompong/sound_manager.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

void main() {
  // Asegúrate de que los bindings de Flutter estén inicializados
  WidgetsFlutterBinding.ensureInitialized();
  // Inicializa el SDK de Mobile Ads
  MobileAds.instance.initialize();
  // Crea una instancia de tu juego.
  final game = PongGame();

  // Ejecuta la aplicación de Flutter, mostrando el juego a través de GameWidget.
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: GameWidget.controlled(
                gameFactory: () => game,
                overlayBuilderMap: {
                  'GameOver': (context, game) {
                    return _buildOverlay(
                      context,
                      game as PongGame,
                      'Perdiste',
                      'Toca para reintentar',
                    );
                  },
                  'YouWin': (context, game) {
                    return _buildOverlay(
                      context,
                      game as PongGame,
                      '¡GANASTE!',
                      'Toca para ir al siguiente nivel',
                    );
                  },
                  'MuteButton': (context, game) {
                    return SettingsMenuOverlay(game: game as PongGame);
                  },
                },
              ),
            ),
            // El banner ahora está fuera del GameWidget, en su propio espacio.
            const BannerAdWidget(),
          ],
        ),
      ),
    ),
  );
}

Widget _buildOverlay(
  BuildContext context,
  PongGame game,
  String title,
  String subtitle,
) {
  return Center(
    child: Card(
      color: Colors.black.withAlpha(150),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 48, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 20, color: Colors.white),
            ),
          ],
        ),
      ),
    ),
  );
}

class SettingsMenuOverlay extends StatefulWidget {
  final PongGame game;
  const SettingsMenuOverlay({super.key, required this.game});

  @override
  State<SettingsMenuOverlay> createState() => _SettingsMenuOverlayState();
}

class _SettingsMenuOverlayState extends State<SettingsMenuOverlay> {
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Colors.white, size: 32),
          onSelected: (value) {
            if (value == 'toggle_mute') {
              setState(() {
                SoundManager.instance.toggleMute();
              });
            }
            // Aquí puedes añadir más casos para futuras opciones
          },
          itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'toggle_mute',
              child: Row(
                children: [
                  // Consulta el estado directamente desde el Singleton para estar siempre sincronizado.
                  Icon(
                    SoundManager.instance.isMusicMuted
                        ? Icons.volume_off
                        : Icons.volume_up,
                    color: Colors.black,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    SoundManager.instance.isMusicMuted
                        ? 'Activar Sonido'
                        : 'Silenciar',
                  ),
                ],
              ),
            ),
            // const PopupMenuDivider(),
            // PopupMenuItem<String>(value: 'opcion_2', child: Text('Otra Opción')),
          ],
        ),
      ),
    );
  }
}
