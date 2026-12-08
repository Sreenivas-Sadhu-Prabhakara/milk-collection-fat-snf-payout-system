import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// Reads and writes the whole book to the device's own storage: one JSON
/// document under one key (SharedPreferences on Android, localStorage in a
/// browser). There is no server and no sync; nothing here opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that would not hand over storage. The app still runs and
  /// still adds up; it just cannot keep anything, and says so.
  BookRepository.unavailable() : _prefs = null;

  /// Versioned so a future format change can migrate instead of guessing.
  static const String storageKey = 'milkcollection.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or corrupt document opens as an empty book: a clerk with a
  /// queue of farmers at 6 a.m. cannot act on a parse error.
  Book load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.empty;
    try {
      return Book.fromJson(jsonDecode(raw));
    } on FormatException {
      return Book.empty;
    }
  }

  /// Returns false if the platform refused to store it.
  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    try {
      return await prefs.setString(storageKey, jsonEncode(book.toJson()));
    } on Exception {
      return false;
    }
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
