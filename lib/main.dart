import 'dart:math';

import 'package:flutter/material.dart';
import 'package:zerobot/phoneview.dart';
import 'package:zerobot/webview.dart';
import 'openai_service.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(debugShowCheckedModeBanner: false, home: Webview());
  }
}
