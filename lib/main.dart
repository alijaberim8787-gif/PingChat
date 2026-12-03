
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/themes/app_theme.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const PingChatApp(),
    ),
  );
}

class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark;
  bool _isLoaded = false;

  ThemeMode get themeMode => _themeMode;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  bool get isLoaded => _isLoaded;

  // بارگذاری تم ذخیره‌شده
  Future<void> loadTheme() async {
    if (_isLoaded) return;

    try {
      final prefs = await SharedPreferences.getInstance();

      final isDark =
          prefs.getBool('ping_chat_dark_mode') ?? true;

      _themeMode = isDark
          ? ThemeMode.dark
          : ThemeMode.light;
    } catch (_) {
      _themeMode = ThemeMode.dark;
    }

    _isLoaded = true;
    notifyListeners();
  }

  // تغییر و ذخیره تم
  Future<void> toggleTheme() async {
    _themeMode = isDarkMode
        ? ThemeMode.light
        : ThemeMode.dark;

    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool(
        'ping_chat_dark_mode',
        isDarkMode,
      );
    } catch (_) {
      // اگر ذخیره تنظیمات ناموفق بود،
      // تم فعلی برنامه همچنان تغییر می‌کند.
    }
  }

  // تنظیم مستقیم تم
  Future<void> setDarkMode(bool value) async {
    final newMode = value
        ? ThemeMode.dark
        : ThemeMode.light;

    if (_themeMode == newMode) return;

    _themeMode = newMode;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool(
        'ping_chat_dark_mode',
        value,
      );
    } catch (_) {
      // خطای ذخیره تنظیمات مانع ادامه کار برنامه نمی‌شود.
    }
  }
}

class PingChatApp extends StatefulWidget {
  const PingChatApp({super.key});

  @override
  State<PingChatApp> createState() => _PingChatAppState();
}

class _PingChatAppState extends State<PingChatApp> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<ThemeProvider>().loadTheme();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp(
          title: 'Ping Chat',
          debugShowCheckedModeBanner: false,

          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,

          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],

          supportedLocales: const [
            Locale('fa', 'IR'),
            Locale('en', 'US'),
          ],

          locale: const Locale('fa', 'IR'),

          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
          },

          home: const SplashScreen(),
        );
      },
    );
  }
}
