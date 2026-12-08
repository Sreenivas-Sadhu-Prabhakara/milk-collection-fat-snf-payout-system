import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/home_screen.dart';
import 'ui/scope.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app storage, the book still opens and
  // still adds up; it just cannot be kept, and the home screen says so.
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BookRepository.unavailable();
  }

  runApp(MilkCollectionApp(store: BookStore(repository)));
}

class MilkCollectionApp extends StatefulWidget {
  const MilkCollectionApp({required this.store, this.today, super.key});

  final BookStore store;

  /// Fixed "today" for tests; the device clock otherwise.
  final DateTime? today;

  @override
  State<MilkCollectionApp> createState() => _MilkCollectionAppState();
}

class _MilkCollectionAppState extends State<MilkCollectionApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BookScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Milk collection payout',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: HomeScreen(today: widget.today),
      ),
    );
  }
}
