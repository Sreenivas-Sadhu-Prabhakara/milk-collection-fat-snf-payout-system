import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:milk_collection/data/book_repository.dart';
import 'package:milk_collection/data/book_store.dart';
import 'package:milk_collection/domain/book.dart';
import 'package:milk_collection/domain/rate_chart.dart';
import 'package:milk_collection/domain/statements.dart';
import 'package:milk_collection/main.dart';

/// The real widget tree over a book held in memory: the counter flow from an
/// empty book to a recorded payout.
Future<BookStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(BookRepository.unavailable());
  await tester.pumpWidget(
    MilkCollectionApp(store: store, today: DateTime.utc(2026, 12, 8)),
  );
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('empty book says what to do first, and warns of no storage', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.textContaining('No members yet'), findsOneWidget);
    expect(find.textContaining('nothing will be kept'), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Save'), matching: find.byType(FilledButton)),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('add a member, take a can, see it priced, pay it out', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('member-name')), 'Lakshmi');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Lakshmi'), findsOneWidget);

    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('code')), '1');
    await tester.enterText(find.byKey(const Key('qty')), '10');
    await tester.enterText(find.byKey(const Key('fat')), '3.5');
    await tester.enterText(find.byKey(const Key('snf')), '8.5');
    await tester.pumpAndSettle();
    expect(find.textContaining('Lakshmi · Cow milk'), findsOneWidget);
    // Example cow chart: 34000 x 3.5% + 23000 x 8.5% per kg x 1.030 = 32.39
    expect(
      find.text('Rate ₹32.39 per litre  ·  Amount ₹323.90'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();

    expect(store.book.deliveries.single.amountMinor, 32390);
    expect(find.textContaining('1 · Lakshmi'), findsOneWidget);

    // A second reading for the same shift replaces, not adds.
    await tester.enterText(find.byKey(const Key('code')), '1');
    await tester.pumpAndSettle();
    expect(find.text('Replace reading'), findsOneWidget);

    await tester.tap(find.text('Payout'));
    await tester.pumpAndSettle();
    expect(find.text('1 Dec 2026 – 10 Dec 2026'), findsOneWidget);
    await tester.tap(find.byKey(const Key('record-payout')));
    await tester.pumpAndSettle();
    expect(find.textContaining('₹323.90 to 1 member'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Record payout').last);
    await tester.pumpAndSettle();

    final payment = store.book.adjustments.single;
    expect(payment.kind, AdjustmentKind.payment);
    expect(payment.amountMinor, 32390);
    expect(balanceFor(store.book, store.book.members.single.id), 0);
  });

  testWidgets('milk below the chart minimum is shown as refused', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    await store.addMember(code: 7, name: 'Gopal', milkType: MilkType.cow);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('code')), '7');
    await tester.enterText(find.byKey(const Key('qty')), '5');
    await tester.enterText(find.byKey(const Key('fat')), '2.5');
    await tester.enterText(find.byKey(const Key('snf')), '8.5');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Fat is below the chart minimum'),
      findsOneWidget,
    );
  });

  testWidgets('the rate chart grid shows the formula and saves new prices', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('Rate chart'));
    await tester.pumpAndSettle();
    expect(find.text('32.39'), findsWidgets); // fat 3.5 / SNF 8.5 cell
    await tester.enterText(find.byKey(const Key('chart-fatPrice')), '400');
    await tester.tap(find.byKey(const Key('chart-save')));
    await tester.pumpAndSettle();
    expect(store.book.cowChart.fatPricePerKgMinor, 40000);

    await tester.enterText(find.byKey(const Key('chart-fatMin')), '9');
    await tester.tap(find.byKey(const Key('chart-save')));
    await tester.pumpAndSettle();
    expect(find.text('Lowest fat is above highest fat.'), findsOneWidget);
    expect(store.book.cowChart.fatMin, 30);
  });
}
