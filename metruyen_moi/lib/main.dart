import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'pages/reading_page.dart';
import 'services/metruyen_api.dart';

void main() => runApp(const MeTruyenApp());

class MeTruyenApp extends StatefulWidget {
  const MeTruyenApp({super.key});

  @override
  State<MeTruyenApp> createState() => _MeTruyenAppState();
}

class _MeTruyenAppState extends State<MeTruyenApp> {
  // Một client dùng chung cho toàn app, đóng khi thoát.
  final MeTruyenApi _api = MeTruyenApi();

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mê Truyện Chữ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        brightness: Brightness.light,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: RootShell(api: _api),
    );
  }
}

/// Khung điều hướng chính với thanh dưới cùng.
class RootShell extends StatefulWidget {
  final MeTruyenApi api;
  const RootShell({super.key, required this.api});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(api: widget.api),
      ReadingPage(api: widget.api),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Truyện mới',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories),
            label: 'Đang đọc',
          ),
        ],
      ),
    );
  }
}
