import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/admin_shell.dart';
import 'features/auth/login_screen.dart';
import 'features/consumer/consumer_shell.dart';
import 'features/rider/rider_shell.dart';
import 'state/app_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DailyDairyApp());
}

class DailyDairyApp extends StatefulWidget {
  const DailyDairyApp({super.key});

  @override
  State<DailyDairyApp> createState() => _DailyDairyAppState();
}

class _DailyDairyAppState extends State<DailyDairyApp> {
  final AppController _app = AppController();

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
          theme: AppTheme.lightTheme(),
          home: _buildHome(),
        );
      },
    );
  }

  Widget _buildHome() {
    if (_app.initializing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('🥛', style: TextStyle(fontSize: 44)),
              SizedBox(height: 12),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }

    if (!_app.isAuthenticated) {
      return LoginScreen(app: _app);
    }

    switch (_app.currentUser!.role) {
      case 'rider':
        return RiderShell(app: _app);
      case 'admin':
        return AdminShell(app: _app);
      case 'consumer':
      default:
        return ConsumerShell(app: _app);
    }
  }
}
