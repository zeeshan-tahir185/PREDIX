import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'controller/leaderboard_day_item.dart';
import 'core/theme/app_theme.dart';
import 'viewmodels/splash_viewmodel.dart';
import 'views/splash/splash_screen.dart';
import 'services/balance_notifier.dart';
import 'services/api_service.dart';

import 'package:flutter/services.dart';

// Global navigator key for navigation from services
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  ApiService.navigatorKey = navigatorKey;

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  runApp(const PredixApp());
}

class PredixApp extends StatelessWidget {
  const PredixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LeaderBoardDateItem()),
        ChangeNotifierProvider(create: (_) => BalanceNotifier()),
        ChangeNotifierProvider(create: (_) => SplashViewModel()),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Predix',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const SplashScreen(),
      ),
    );
  }
}
