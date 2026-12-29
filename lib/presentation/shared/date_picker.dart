import 'dart:math';
import 'package:flutter/material.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';

/// The package's dialog is small, so scale it up as far as the screen allows.
Future<Jalali?> pickJalali(BuildContext context, Jalali initial) =>
    showPersianDatePicker(
      context: context,
      initialDate: initial,
      firstDate: Jalali(1350),
      lastDate: Jalali(1450, 12, 29),
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        final scale =
            max(1.0, min(1.4, min(size.width / 340, size.height / 540)));
        return Transform.scale(scale: scale, child: child);
      },
    );
