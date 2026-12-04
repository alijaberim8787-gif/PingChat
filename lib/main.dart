import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/themes/app_theme.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // خواندن تم ذخیره شده در گوشی
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('is_dark_mode') ?? true;

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(isDark),
      child: const PingChatApp(),
    ),
  );
}

// کلاس مدیریت تم
class ThemeProvider extends ChangeNotifier {
  ThemeMode themeMode;
  ThemeProvider(bool isDark) : themeMode = isDark ? ThemeMode.dark : ThemeMode.light;

  bool get isDarkMode => themeMode == ThemeMode.dark;

  Future<void> toggleTheme() async {
    themeMode = isDarkMode ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', themeMode == ThemeMode.dark);
    notifyListeners(); // باعث آپدیت شدن کل برنامه می‌شود
  }
}

class PingChatApp extends StatelessWidget {
  const PingChatApp({super.key});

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
          supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
          locale: const Locale('fa', 'IR'),
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl, // راست‌چین کردن کل برنامه
              child: child!,
            );
          },
          home: const SplashScreen(),
        );
      },
    );
  }
}