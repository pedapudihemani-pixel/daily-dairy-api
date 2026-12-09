import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/consumer/consumer_shell.dart';
import 'features/rider/rider_shell.dart';
import 'features/splash/splash_screen.dart';
import 'state/app_controller.dart';
import 'widgets/empty_state_view.dart';

final GlobalKey<ScaffoldMessengerState> _messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
  );
  await PushNotificationService.initialize(messengerKey: _messengerKey);
  runApp(const DailyDairyApp());
}

class DailyDairyApp extends StatefulWidget {
  const DailyDairyApp({super.key});

  @override
  State<DailyDairyApp> createState() => _DailyDairyAppState();
}

class _DailyDairyAppState extends State<DailyDairyApp> {
  final AppController _app = AppController();
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    _app.init();
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _app,
      builder: (context, _) {
        return MaterialApp(
          title: 'Daily Dairy',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messengerKey,
          theme: AppTheme.lightTheme(),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: _buildHome(),
          ),
        );
      },
    );
  }

  Widget _buildHome() {
    if (!_splashDone || _app.initializing) {
      return SplashScreen(
        key: const ValueKey('splash'),
        onFinished: () {
          if (mounted) setState(() => _splashDone = true);
        },
      );
    }

    if (!_app.isAuthenticated) {
      return LoginScreen(key: const ValueKey('login'), app: _app);
    }

    switch (_app.currentUser!.role) {
      case 'rider':
        return RiderShell(key: const ValueKey('rider'), app: _app);
      case 'admin':
        return Scaffold(
          key: const ValueKey('admin_notice'),
          body: EmptyStateView(
            icon: Icons.admin_panel_settings_outlined,
            title: 'Admin Operations Web Console',
            message: 'Please sign in at the dedicated Web Admin Panel (/admin).',
            actionLabel: 'Sign Out',
            onAction: _app.logout,
          ),
        );
      case 'consumer':
      default:
        return ConsumerShell(key: const ValueKey('consumer'), app: _app);
    }
  }
}
