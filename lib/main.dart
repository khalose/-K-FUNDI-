import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const FundiApp());
}

class FundiApp extends StatelessWidget {
  const FundiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FundiApp',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121413),
        primaryColor: const Color(0xFF0A3C26),

        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF0A3C26),
          secondary: Color(0xFF1B5E20),
          surface: Color(0xFF1E2220),
          onPrimary: Color(0xFFE4E8E5),
          onSurface: Color(0xFFE4E8E5),
        ),

        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: Color(0xFFE4E8E5),
            fontWeight: FontWeight.bold,
          ),
          bodyLarge: TextStyle(color: Color(0xFFE4E8E5)),
          bodyMedium: TextStyle(color: Color(0xFF8A958F)),
        ),

        appBarTheme: const AppBarTheme(
          backgroundColor: Color.fromARGB(255, 6, 13, 10),
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Color(0xFFE4E8E5),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: Color(0xFFE4E8E5)),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0A3C26),
            foregroundColor: const Color(0xFFE4E8E5),
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1E2220),

          labelStyle: const TextStyle(color: Color(0xFF8A958F)),

          hintStyle: const TextStyle(color: Color(0xFF8A958F), fontSize: 14),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF1E2220), width: 1),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF1B5E20), width: 1.5),
          ),
        ),

        chipTheme: ChipThemeData(
          backgroundColor: const Color(0xFF1E2220),
          selectedColor: const Color(0xFF0A3C26),
          labelStyle: const TextStyle(color: Color(0xFFE4E8E5)),
          secondaryLabelStyle: const TextStyle(color: Color(0xFFE4E8E5)),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),

      home: const AuthGate(),
    );
  }
}
