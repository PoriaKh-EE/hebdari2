/// Persian/Arabic digits to Latin.
String toLatinDigits(String s) => s.replaceAllMapped(RegExp('[۰-۹٠-٩]'), (m) {
      final c = m[0]!.codeUnitAt(0);
      return '${c - (c >= 0x06F0 ? 0x06F0 : 0x0660)}';
    });

/// Unifies Arabic ي/ك with Persian ی/ک so search finds both.
String normalizeFa(String s) =>
    toLatinDigits(s.trim()).replaceAll('ي', 'ی').replaceAll('ك', 'ک');
