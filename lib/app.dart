import 'package:flutter/material.dart';

import 'screens/monitor_screen.dart';
import 'theme.dart';

class EcrApp extends StatelessWidget {
  const EcrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ECR Monitor',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.dark(
          primary: kAmber,
          surface: kBg,
          onSurface: kInk,
        ),
      ),
      home: const MonitorScreen(),
    );
  }
}
