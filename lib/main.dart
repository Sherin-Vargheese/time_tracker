import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_screen.dart';
import 'providers/theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);

    // Color Palette
    const primaryGreen = Color(0xFF278B4F);
    const darkGreen = Color(0xFF17683B);
    const highlightGreen = Color(0xFF2BA878);
    const softMint = Color(0xFFC7F7CB);
    const nearWhite = Color(0xFFF8FEF9);

    // Dark Mode Palette
    const darkBg = Color(0xFF121212);
    const darkSurface = Color(0xFF1E1E1E);

    return MaterialApp(
      title: 'Office & Break Tracker',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
          primary: primaryGreen,
          secondary: highlightGreen,
          surface: nearWhite,
          background: softMint,
          onPrimary: Colors.white,
        ),
        scaffoldBackgroundColor: softMint,
        appBarTheme: const AppBarTheme(
          backgroundColor: softMint,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: darkGreen,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: darkGreen),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(enableFeedback: false),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(enableFeedback: false),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(enableFeedback: false),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(enableFeedback: false),
        ),
        listTileTheme: const ListTileThemeData(
          enableFeedback: false,
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: SegmentedButton.styleFrom(
            enableFeedback: false,
            selectedBackgroundColor: primaryGreen,
            selectedForegroundColor: Colors.white,
            foregroundColor: darkGreen,
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
          brightness: Brightness.dark,
          primary: highlightGreen,
          secondary: primaryGreen,
          surface: darkSurface,
          background: darkBg,
          onPrimary: Colors.white,
        ),
        scaffoldBackgroundColor: darkBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: darkBg,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: Colors.white),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(enableFeedback: false),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(enableFeedback: false),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(enableFeedback: false),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(enableFeedback: false),
        ),
        listTileTheme: const ListTileThemeData(
          enableFeedback: false,
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: SegmentedButton.styleFrom(
            enableFeedback: false,
            selectedBackgroundColor: highlightGreen,
            selectedForegroundColor: Colors.white,
            foregroundColor: Colors.white70,
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
