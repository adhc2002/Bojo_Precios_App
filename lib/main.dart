import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'screens/shared/splash_screen.dart';
import 'screens/shared/welcome_screen.dart';
import 'screens/client/catalogo_screen.dart';
import 'screens/associate/login_asociado_screen.dart';
import 'screens/associate/dashboard_asociado_screen.dart';
import 'screens/associate/inventario_auditoria_screen.dart';
import 'screens/associate/verificar_codigo_screen.dart';
import 'services/dispositivo_service.dart';
import 'services/session_service.dart';
import 'models/producto.dart';

const AndroidNotificationChannel canalAltaImportancia =
    AndroidNotificationChannel(
      'bojo_alertas_urgentes',
      'Notificaciones de Pedidos',
      description: 'Canal para avisos urgentes de nuevos mercados y entregas.',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

final FlutterLocalNotificationsPlugin pluginNotificaciones =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Configurar persistencia de Firebase Auth para web
  if (kIsWeb) {
    await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
  }

  // Inicializar SessionService (lee SharedPreferences)
  await SessionService().inicializar();

  // Carrito persistente del cliente (sobrevive a refresh en web/iOS)
  await MemoriaApp.cargar();

  // NOTE: Google redirect processing moved to LoginClienteScreen.

  // Firestore: persistencia multi-tab en web, single-tab en móvil
  // Cache acotado para no agotar memoria en iOS/web
  const int cacheLimite = 80 * 1024 * 1024; // 80 MB
  if (kIsWeb) {
    FirebaseFirestore.instance.settings = Settings(
      persistenceEnabled: true,
      cacheSizeBytes: cacheLimite,
      webPersistentTabManager: WebPersistentMultipleTabManager(),
    );
  } else {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: cacheLimite,
    );
  }

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  if (!kIsWeb) {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);

    await pluginNotificaciones.initialize(settings: initializationSettings);

    await pluginNotificaciones
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(canalAltaImportancia);

    await FirebaseMessaging.instance.subscribeToTopic('precios_bojo');
  }

  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );

  runApp(const BojoApp());
}

class BojoApp extends StatefulWidget {
  const BojoApp({super.key});

  @override
  State<BojoApp> createState() => _BojoAppState();
}

class _BojoAppState extends State<BojoApp> {
  final DispositivoService _dispositivoService = DispositivoService();
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();

    _inicializarNotificacionesSeguras();

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;

      if (notification != null && !kIsWeb) {
        pluginNotificaciones.show(
          id: notification.hashCode,
          title: notification.title,
          body: notification.body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              canalAltaImportancia.id,
              canalAltaImportancia.name,
              channelDescription: canalAltaImportancia.description,
              importance: Importance.max,
              priority: Priority.high,
              icon: '@mipmap/launcher_icon',
              playSound: true,
              enableVibration: true,
            ),
          ),
        );
      }

      if (notification != null) {
        _scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              '${notification.title}: ${notification.body}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            backgroundColor: Colors.green.shade800,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    });
  }

  /// Solicita permisos FCM y guarda el token.
  /// El token se guarda en SharedPreferences como 'fcm_token'
  /// (clave genérica, NO es de sesión). Se registra el dispositivo
  /// solo si ya hay una sesión activa.
  Future<void> _inicializarNotificacionesSeguras() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;

      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        String? token = await messaging.getToken().timeout(
          const Duration(seconds: 5),
          onTimeout: () => null,
        );

        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('fcm_token', token);
          debugPrint("Token FCM Guardado: ${token.substring(0, 12)}...");
        }

    messaging.onTokenRefresh.listen((newToken) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('fcm_token', newToken);
          _registrarDispositivoSiLogueado();
        }).onError((e) {
          debugPrint("Error en token refresh: $e");
        });

        _registrarDispositivoSiLogueado();
      }
    } catch (e) {
      debugPrint("Intento de notificación bloqueado: $e");
    }
  }

  /// Registra el dispositivo en Firestore solo si hay sesión activa.
  /// Separa identidad del dispositivo (visitor_id) de la sesión del usuario.
  Future<void> _registrarDispositivoSiLogueado() async {
    try {
      final session = SessionService();
      if (!session.isLoggedIn) return;

      String usuarioId = '';
      String usuarioTipo = 'cliente';
      String nombre = '';

      if (session.esSocio) {
        usuarioId = session.socioId;
        usuarioTipo = 'socio';
        nombre = session.socioNombre;
      } else if (session.esCliente) {
        usuarioId = session.clienteCedula;
        usuarioTipo = 'cliente';
        nombre = session.clienteNombre;
      }

      if (usuarioId.isNotEmpty) {
        await _dispositivoService.registrarDispositivo(
          usuarioId: usuarioId,
          usuarioTipo: usuarioTipo,
          usuarioNombre: nombre,
        );
      }
    } catch (e) {
      debugPrint("Error registrando dispositivo: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Productores Bojo',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      theme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: Colors.black,
        useMaterial3: true,
      ),
      builder: (context, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            bool esPantallaGrande = constraints.maxWidth > 600;

            return Container(
              color: esPantallaGrande ? const Color(0xFF0F172A) : Colors.black,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    esPantallaGrande ? 30 : 0,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        size: Size(
                          esPantallaGrande ? 450 : constraints.maxWidth,
                          constraints.maxHeight,
                        ),
                      ),
                      child: child!,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/welcome': (context) => const WelcomeScreen(),
        '/login_asociado': (context) => const LoginAsociadoScreen(),
        '/catalogo': (context) => const CatalogoScreen(),
        '/inventariador_dashboard': (context) =>
            const DashboardAsociadoScreen(),
        '/inventariador_auditoria': (context) =>
            const InventarioAuditoriaScreen(),
        '/verificar_codigo': (context) => const VerificarCodigoScreen(),
      },
    );
  }
}
