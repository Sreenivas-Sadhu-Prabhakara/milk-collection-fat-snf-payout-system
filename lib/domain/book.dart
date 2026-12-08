/// The collection centre's book: members, every shift's deliveries, and the
/// deductions and payments that make up each member's passbook.
///
/// Immutable: every change returns a new [Book], so the store can write the
/// whole thing in one go and nothing is half-updated.
library;

import 'cycle.dart';
import 'dates.dart';
import 'money.dart';
import 'rate_chart.dart';

/// Morning and evening collection.
enum Shift {
  morning('AM', 'Morning'),
  evening('PM', 'Evening');

  const Shift(this.short, this.label);
  final String short;
  final String label;

  static Shift fromName(String? name) =>
      Shift.values.firstWhere((s) => s.name == name, orElse: () => morning);
}

class Member {
  const Member({
    required this.id,
    required this.code,
    required this.name,
    required this.milkType,
    this.phone = '',
  });

  final String id;

  /// The member number the farmer says at the counter and the clerk types.
  final int code;
  final String name;
  final MilkType milkType;
  final String phone;

  Member copyWith({String? name, MilkType? milkType, String? phone}) => Member(
    id: id,
    code: code,
    name: name ?? this.name,
    milkType: milkType ?? this.milkType,
    phone: phone ?? this.phone,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'code': code,
    'name': name,
    'milkType': milkType.name,
    'phone': phone,
  };

  static Member? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final code = json['code'];
    final name = json['name'];
    if (id is! String || code is! int || name is! String) return null;
    return Member(
      id: id,
      code: code,
      name: name,
      milkType: MilkType.fromName(json['milkType'] as String?),
      phone: json['phone'] is String ? json['phone'] as String : '',
    );
  }
}

/// One member's milk at one shift, priced when it was taken.
///
/// The rate and amount are frozen into the record: changing the chart later
/// never rewrites what a farmer was already credited.
class Delivery {
  const Delivery({
    required this.id,
    required this.memberId,
    required this.day,
    required this.shift,
    required this.milkType,
    required this.unit,
    required this.quantityMilli,
    required this.fat,
    required this.snf,
    required this.outcome,
    required this.rateMinor,
    required this.amountMinor,
  });

  final String id;
  final String memberId;
  final DateTime day;
  final Shift shift;
  final MilkType milkType;
  final ChartUnit unit;

  /// Thousandths of a litre or kg, per [unit].
  final int quantityMilli;

  /// Readings as taken, tenths of a percent.
  final int fat;
  final int snf;

  final RateOutcome outcome;

  /// Rate per unit applied, minor units; 0 for refused milk.
  final int rateMinor;
  final int amountMinor;

  bool get accepted =>
      outcome == RateOutcome.ok || outcome == RateOutcome.capped;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'memberId': memberId,
    'day': isoDay(day),
    'shift': shift.name,
    'milkType': milkType.name,
    'unit': unit.name,
    'quantityMilli': quantityMilli,
    'fat': fat,
    'snf': snf,
    'outcome': outcome.name,
    'rateMinor': rateMinor,
    'amountMinor': amountMinor,
  };

  static Delivery? fromJson(Object? json) {
    if (json is! Map) return null;
    final day = parseIsoDay(json['day'] as String?);
    final ints = <String>[
      'quantityMilli', 'fat', 'snf', 'rateMinor', 'amountMinor', //
    ];
    if (json['id'] is! String || json['memberId'] is! String || day == null) {
      return null;
    }
    if (ints.any((k) => json[k] is! int)) return null;
    return Delivery(
      id: json['id'] as String,
      memberId: json['memberId'] as String,
      day: day,
      shift: Shift.fromName(json['shift'] as String?),
      milkType: MilkType.fromName(json['milkType'] as String?),
      unit: ChartUnit.fromName(json['unit'] as String?),
      quantityMilli: json['quantityMilli'] as int,
      fat: json['fat'] as int,
      snf: json['snf'] as int,
      outcome: RateOutcome.values.firstWhere(
        (o) => o.name == json['outcome'],
        orElse: () => RateOutcome.ok,
      ),
      rateMinor: json['rateMinor'] as int,
      amountMinor: json['amountMinor'] as int,
    );
  }
}

/// Passbook lines that are not milk.
enum AdjustmentKind {
  /// Cattle feed, an advance, a loan instalment, a test fee: taken off the
  /// member's next payout.
  deduction('Deduction'),

  /// Money handed to the member.
  payment('Payment');

  const AdjustmentKind(this.label);
  final String label;
}

class Adjustment {
  const Adjustment({
    required this.id,
    required this.memberId,
    required this.day,
    required this.kind,
    required this.amountMinor,
    this.note = '',
    this.cycleKey,
  });

  final String id;
  final String memberId;
  final DateTime day;
  final AdjustmentKind kind;

  /// Always positive; [kind] says which way it moves the balance.
  final int amountMinor;
  final String note;

  /// Set on payments made by a payout run, naming the cycle they settle.
  final String? cycleKey;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'memberId': memberId,
    'day': isoDay(day),
    'kind': kind.name,
    'amountMinor': amountMinor,
    'note': note,
    'cycleKey': ?cycleKey,
  };

  static Adjustment? fromJson(Object? json) {
    if (json is! Map) return null;
    final day = parseIsoDay(json['day'] as String?);
    final amount = json['amountMinor'];
    if (json['id'] is! String ||
        json['memberId'] is! String ||
        day == null ||
        amount is! int ||
        amount <= 0) {
      return null;
    }
    return Adjustment(
      id: json['id'] as String,
      memberId: json['memberId'] as String,
      day: day,
      kind: json['kind'] == 'payment'
          ? AdjustmentKind.payment
          : AdjustmentKind.deduction,
      amountMinor: amount,
      note: json['note'] is String ? json['note'] as String : '',
      cycleKey: json['cycleKey'] as String?,
    );
  }
}

/// The largest single amount the book accepts, in minor units (10 crore
/// rupees / pesos): far above any real delivery, low enough that no sum of a
/// year's book can lose precision.
const int maxAmountMinor = 1000000000;

/// The largest single delivery, in thousandths (10,000 L or kg).
const int maxQuantityMilli = 10000000;

class Book {
  const Book({
    this.centreName = '',
    this.currency = Currency.inr,
    this.scheme = CycleScheme.tenDay,
    this.cowChart = RateChart.exampleCow,
    this.buffaloChart = RateChart.exampleBuffalo,
    this.members = const <Member>[],
    this.deliveries = const <Delivery>[],
    this.adjustments = const <Adjustment>[],
  });

  static const Book empty = Book();

  final String centreName;
  final Currency currency;
  final CycleScheme scheme;
  final RateChart cowChart;
  final RateChart buffaloChart;
  final List<Member> members;
  final List<Delivery> deliveries;
  final List<Adjustment> adjustments;

  RateChart chartFor(MilkType type) =>
      type == MilkType.cow ? cowChart : buffaloChart;

  Member? memberById(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Member? memberByCode(int code) {
    for (final m in members) {
      if (m.code == code) return m;
    }
    return null;
  }

  /// The next free member number.
  int get nextCode =>
      members.fold<int>(0, (max, m) => m.code > max ? m.code : max) + 1;

  /// This member's delivery at this shift, if one was already taken.
  Delivery? deliveryAt(String memberId, DateTime day, Shift shift) {
    for (final d in deliveries) {
      if (d.memberId == memberId && d.day == day && d.shift == shift) return d;
    }
    return null;
  }

  List<Delivery> deliveriesAt(DateTime day, Shift shift) =>
      deliveries.where((d) => d.day == day && d.shift == shift).toList();

  Book copyWith({
    String? centreName,
    Currency? currency,
    CycleScheme? scheme,
    RateChart? cowChart,
    RateChart? buffaloChart,
    List<Member>? members,
    List<Delivery>? deliveries,
    List<Adjustment>? adjustments,
  }) => Book(
    centreName: centreName ?? this.centreName,
    currency: currency ?? this.currency,
    scheme: scheme ?? this.scheme,
    cowChart: cowChart ?? this.cowChart,
    buffaloChart: buffaloChart ?? this.buffaloChart,
    members: members ?? this.members,
    deliveries: deliveries ?? this.deliveries,
    adjustments: adjustments ?? this.adjustments,
  );

  Book withChart(MilkType type, RateChart chart) => type == MilkType.cow
      ? copyWith(cowChart: chart)
      : copyWith(buffaloChart: chart);

  /// Adds or replaces a member (matched by id).
  Book withMember(Member member) => copyWith(
    members: [
      for (final m in members)
        if (m.id != member.id) m,
      member,
    ]..sort((a, b) => a.code.compareTo(b.code)),
  );

  /// Adds a delivery, replacing any earlier one for the same member and
  /// shift — a centre takes one can per member per shift, and a re-test
  /// corrects the first reading rather than adding a second can.
  Book withDelivery(Delivery delivery) => copyWith(
    deliveries: [
      for (final d in deliveries)
        if (!(d.memberId == delivery.memberId &&
                d.day == delivery.day &&
                d.shift == delivery.shift) &&
            d.id != delivery.id)
          d,
      delivery,
    ],
  );

  Book withoutDelivery(String id) =>
      copyWith(deliveries: deliveries.where((d) => d.id != id).toList());

  Book withAdjustment(Adjustment adjustment) =>
      copyWith(adjustments: [...adjustments, adjustment]);

  Book withoutAdjustment(String id) =>
      copyWith(adjustments: adjustments.where((a) => a.id != id).toList());

  /// Members can only be removed while nothing is recorded against them:
  /// a passbook with history is a record the farmer is owed.
  bool canRemoveMember(String id) =>
      !deliveries.any((d) => d.memberId == id) &&
      !adjustments.any((a) => a.memberId == id);

  Book withoutMember(String id) => canRemoveMember(id)
      ? copyWith(members: members.where((m) => m.id != id).toList())
      : this;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': 1,
    'centreName': centreName,
    'currency': currency.code,
    'scheme': scheme.name,
    'cowChart': cowChart.toJson(),
    'buffaloChart': buffaloChart.toJson(),
    'members': [for (final m in members) m.toJson()],
    'deliveries': [for (final d in deliveries) d.toJson()],
    'adjustments': [for (final a in adjustments) a.toJson()],
  };

  /// Reads a stored book. Unreadable records are dropped, not guessed at.
  static Book fromJson(Object? json) {
    if (json is! Map) return Book.empty;
    List<T> list<T>(String key, T? Function(Object?) read) {
      final raw = json[key];
      if (raw is! List) return <T>[];
      return [
        for (final item in raw)
          if (read(item) case final T value) value,
      ];
    }

    return Book(
      centreName: json['centreName'] is String
          ? json['centreName'] as String
          : '',
      currency: Currency.fromCode(json['currency'] as String?),
      scheme: CycleScheme.fromName(json['scheme'] as String?),
      cowChart: RateChart.fromJson(json['cowChart'], RateChart.exampleCow),
      buffaloChart: RateChart.fromJson(
        json['buffaloChart'],
        RateChart.exampleBuffalo,
      ),
      members: list('members', Member.fromJson)
        ..sort((a, b) => a.code.compareTo(b.code)),
      deliveries: list('deliveries', Delivery.fromJson),
      adjustments: list('adjustments', Adjustment.fromJson),
    );
  }
}
