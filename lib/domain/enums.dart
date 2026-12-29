/// dbValue strings match the original WinForms app.
enum TxType {
  debt('بدهی'),
  credit('بستانکاری');

  const TxType(this.dbValue);
  final String dbValue;
}

enum Currency {
  toman('تومان'),
  dollar('دلار'),
  gold('طلا');

  const Currency(this.dbValue);
  final String dbValue;
}

enum AccountKind {
  rial('تومان / ریال', 'تومان'),
  usd('دلاری', 'دلار'),
  gold('طلایی', 'سوت');

  const AccountKind(this.label, this.unit);
  final String label, unit;

  Currency get currency => switch (this) {
        rial => Currency.toman,
        usd => Currency.dollar,
        gold => Currency.gold,
      };
}

extension CurrencyUnit on Currency {
  String get unit => this == Currency.gold ? 'سوت' : dbValue;
  String get label => this == Currency.gold ? 'طلا (سوت)' : dbValue;
}
