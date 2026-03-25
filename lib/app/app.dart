import 'package:flutter/material.dart';
import 'package:optitrace/core/theme/app_theme.dart';
import 'package:optitrace/features/startup/presentation/startup_screen.dart';

class OptiTraceApp extends StatelessWidget {
  const OptiTraceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OptiTrace Pro',
      theme: AppTheme.dark(),
      debugShowCheckedModeBanner: false,
      home: const StartupScreen(),
    );
  }
}
