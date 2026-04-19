import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/igris_app_state.dart';
import 'screens/igris_shell.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const IgrisApp());
}

class IgrisApp extends StatelessWidget {
  const IgrisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => IgrisAppState(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Igris',
        theme: AppTheme.theme,
        home: const IgrisShell(),
      ),
    );
  }
}
