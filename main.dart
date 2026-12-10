import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_services.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await services.init();
  runApp(const KampusRehberiApp());
}

class KampusRehberiApp extends StatelessWidget {
  const KampusRehberiApp({super.key});

  @override
  Widget build(BuildContext context) {
    const yellow = Color(0xFFFFD600);
    return MaterialApp(
      title: 'Kampüs Rehberi',
      debugShowCheckedModeBanner: false,
      // Yüksek kontrast: siyah zemin + sarı vurgular (az görenler için okunaklı)
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          primary: yellow,
          onPrimary: Colors.black,
          secondary: yellow,
          surface: Color(0xFF121212),
          onSurface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.black,
          foregroundColor: yellow,
          titleTextStyle: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: yellow),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(fontSize: 22),
          bodyMedium: TextStyle(fontSize: 20),
          titleLarge: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
        listTileTheme: const ListTileThemeData(
          titleTextStyle: TextStyle(fontSize: 22, color: Colors.white),
          subtitleTextStyle: TextStyle(fontSize: 16, color: Colors.white70),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
