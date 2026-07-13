import 'package:flutter/material.dart';

import 'core/config.dart';
import 'feats/counter/presentation/pages/counter_page.dart';
import 'shared/theme.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const CounterPage(),
    );
  }
}
