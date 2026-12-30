import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:nasa_apod_app/screens/home_screen.dart';
import 'package:nasa_apod_app/screens/loading_screen.dart';
import 'package:nasa_apod_app/screens/settings_screen.dart';
import 'package:nasa_apod_app/screens/submit_screen.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/services/day_focus.dart';
import 'package:nasa_apod_app/services/saved_provider.dart';
import 'package:nasa_apod_app/services/settings_provider.dart';
import 'package:nasa_apod_app/strings.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:provider/provider.dart';

void main() => runApp(const MyApp());

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void dispose() {
    Hive.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Providers are created when first read, after LoadingScreen has opened Hive.
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SavedProvider>(create: (_) => SavedProvider()),
        ChangeNotifierProvider<SettingsProvider>(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<Archive>(create: (_) => Archive()),
        ChangeNotifierProvider<DayFocus>(create: (_) => DayFocus()),
      ],
      child: MaterialApp(
        title: Strings.appTitle,
        debugShowCheckedModeBanner: false,
        theme: skyTheme(),
        darkTheme: skyTheme(),
        themeMode: ThemeMode.dark,
        initialRoute: LoadingScreen.routeName,
        routes: {
          LoadingScreen.routeName: (_) => LoadingScreen(),
          HomeScreen.routeName: (_) => const HomeScreen(),
          SubmitScreen.routeName: (_) => SubmitScreen(),
          SettingsScreen.routeName: (_) => SettingsScreen(),
        },
      ),
    );
  }
}
