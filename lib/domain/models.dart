import '../core/utils/jalali_utils.dart';
import 'enums.dart';

typedef Balance = ({double debt, double credit});

class Profile {
  const Profile({required this.id, required this.name, required this.type});
  final int id;
  final String name;
  final String type;
}

class Person {
  const Person({
    this.id = 0, // 0 = not saved yet
    required this.profileId,
    required this.name,
    this.phone = '',
    this.address = '',
    this.notes = '',
  });
  final int id, profileId;
  final String name, phone, address, notes;
}

class LedgerEntry {
  const LedgerEntry({
    this.id = 0, // 0 = not saved yet
    required this.personId,
    required this.date,
    required this.type,
    required this.amount,
    required this.currency,
    this.description = '',
    this.done = false,
    this.settledDate,
    this.rentId,
    this.settleNote = '',
    this.settleMove,
  });
  final int id, personId;
  final String date, description;
  final TxType type;
  final double amount;
  final Currency currency;
  final bool done;
  final String? settledDate, settleMove;
  final String settleNote;
  final String? rentId;

  /// A rent installment that is not due yet.
  bool get upcoming => rentId != null && date.compareTo(todayJalali()) > 0;
}

typedef ReportRow = ({LedgerEntry entry, Person person});
