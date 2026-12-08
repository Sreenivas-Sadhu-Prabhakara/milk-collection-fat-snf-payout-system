import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import '../domain/cycle.dart';
import '../domain/money.dart';
import '../domain/rate_chart.dart';
import '../domain/statements.dart';
import 'book_repository.dart';

/// Holds the book on screen and writes every change straight to the device.
///
/// All arithmetic lives in `lib/domain`; this class decides when to save and
/// where new ids come from.
class BookStore extends ChangeNotifier {
  BookStore(this._repository) : _book = _repository.load();

  final BookRepository _repository;

  Book _book;
  Book get book => _book;

  bool get isPersistent => _repository.isPersistent;

  /// Set when the last write could not be stored, so the UI can say so.
  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  /// Ids only need to be unique inside one device's book.
  String newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device did not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// Prices and records one member's milk for a shift, replacing any earlier
  /// reading for the same shift. Returns null if the input is out of range.
  Future<Delivery?> recordDelivery({
    required Member member,
    required DateTime day,
    required Shift shift,
    required int quantityMilli,
    required int fat,
    required int snf,
  }) async {
    if (quantityMilli <= 0 || quantityMilli > maxQuantityMilli) return null;
    if (fat <= 0 || fat > 150 || snf < 0 || snf > 150) return null;
    final chart = _book.chartFor(member.milkType);
    final priced = priceDelivery(
      chart,
      quantityMilli: quantityMilli,
      fat: fat,
      snf: snf,
    );
    final delivery = Delivery(
      id: newId('d'),
      memberId: member.id,
      day: day,
      shift: shift,
      milkType: member.milkType,
      unit: chart.unit,
      quantityMilli: quantityMilli,
      fat: fat,
      snf: snf,
      outcome: priced.lookup.outcome,
      rateMinor: priced.lookup.rateMinor ?? 0,
      amountMinor: priced.amountMinor,
    );
    await _commit(_book.withDelivery(delivery));
    return delivery;
  }

  Future<void> deleteDelivery(String id) => _commit(_book.withoutDelivery(id));

  /// Adds a member; null if the code is taken or the name is blank.
  Future<Member?> addMember({
    required int code,
    required String name,
    required MilkType milkType,
    String phone = '',
  }) async {
    if (code <= 0 || name.trim().isEmpty) return null;
    if (_book.memberByCode(code) != null) return null;
    final member = Member(
      id: newId('m'),
      code: code,
      name: name.trim(),
      milkType: milkType,
      phone: phone.trim(),
    );
    await _commit(_book.withMember(member));
    return member;
  }

  Future<void> updateMember(Member member) => _commit(_book.withMember(member));

  Future<bool> removeMember(String id) async {
    if (!_book.canRemoveMember(id)) return false;
    await _commit(_book.withoutMember(id));
    return true;
  }

  Future<Adjustment?> addAdjustment({
    required String memberId,
    required DateTime day,
    required AdjustmentKind kind,
    required int amountMinor,
    String note = '',
  }) async {
    if (amountMinor <= 0 || amountMinor > maxAmountMinor) return null;
    if (_book.memberById(memberId) == null) return null;
    final a = Adjustment(
      id: newId('a'),
      memberId: memberId,
      day: day,
      kind: kind,
      amountMinor: amountMinor,
      note: note.trim(),
    );
    await _commit(_book.withAdjustment(a));
    return a;
  }

  Future<void> deleteAdjustment(String id) =>
      _commit(_book.withoutAdjustment(id));

  /// Records a payment for every member with something payable in [cycle].
  /// Returns how many payments were written.
  Future<int> recordPayout(Cycle cycle) async {
    final payments = payoutPayments(_book, cycle, () => newId('p'));
    if (payments.isEmpty) return 0;
    var next = _book;
    for (final p in payments) {
      next = next.withAdjustment(p);
    }
    await _commit(next);
    return payments.length;
  }

  /// Saves a chart; refuses one that is not valid.
  Future<bool> setChart(MilkType type, RateChart chart) async {
    if (!chart.isValid) return false;
    await _commit(_book.withChart(type, chart));
    return true;
  }

  Future<void> setCentreName(String name) =>
      _commit(_book.copyWith(centreName: name.trim()));

  Future<void> setCurrency(Currency currency) =>
      _commit(_book.copyWith(currency: currency));

  Future<void> setScheme(CycleScheme scheme) =>
      _commit(_book.copyWith(scheme: scheme));

  /// The whole book as JSON, for a manual backup.
  String backupJson() =>
      const JsonEncoder.withIndent(' ').convert(_book.toJson());

  /// Replaces the book with a pasted backup. Returns false, changing nothing,
  /// if the text is not a backup of this app.
  Future<bool> restoreBackup(String text) async {
    try {
      final json = jsonDecode(text);
      if (json is! Map || json['format'] != 1) return false;
      await _commit(Book.fromJson(json));
      return true;
    } on FormatException {
      return false;
    }
  }

  /// Empties the book on this device. The caller must confirm first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _book = Book.empty;
    notifyListeners();
  }
}
