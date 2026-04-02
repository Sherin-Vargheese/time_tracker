import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // New Color Palette
    const primaryGreen = Color(0xFF278B4F);
    const darkGreen = Color(0xFF17683B);
    const highlightGreen = Color(0xFF2BA878);
    const softMint = Color(0xFFC7F7CB);
    const nearWhite = Color(0xFFF8FEF9);
    
    return MaterialApp(
      title: 'Office & Break Tracker',
      debugShowCheckedModeBanner: false,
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
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            enableFeedback: false,
            backgroundColor: MaterialStateProperty.resolveWith<Color?>((states) {
              if (states.contains(MaterialState.selected)) {
                return primaryGreen;
              }
              return Colors.transparent;
            }),
            foregroundColor: MaterialStateProperty.resolveWith<Color?>((states) {
              if (states.contains(MaterialState.selected)) {
                return Colors.white;
              }
              return darkGreen;
            }),
            side: MaterialStateProperty.all(const BorderSide(color: primaryGreen)),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            enableFeedback: false,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            enableFeedback: false,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            enableFeedback: false,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            enableFeedback: false,
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
