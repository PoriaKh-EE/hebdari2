import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Options = ({bool sharedBanks, bool popup, int remindDays});

class OptionsSetting extends Notifier<Options> {
  @override
  Options build() {
    _load();
    return (sharedBanks: false, popup: true, remindDays: 3);
  }

  Future<void> _load() async {
    final p = SharedPreferencesAsync();
    state = (
      sharedBanks: await p.getBool('sharedBanks') ?? false,
      popup: await p.getBool('rentPopup') ?? true,
      remindDays: await p.getInt('remindDays') ?? 3,
    );
  }

  Future<void> set({bool? sharedBanks, bool? popup, int? remindDays}) async {
    state = (
      sharedBanks: sharedBanks ?? state.sharedBanks,
      popup: popup ?? state.popup,
      remindDays: remindDays ?? state.remindDays
    );
    final p = SharedPreferencesAsync();
    await p.setBool('sharedBanks', state.sharedBanks);
    await p.setBool('rentPopup', state.popup);
    await p.setInt('remindDays', state.remindDays);
  }
}

final optionsProvider =
    NotifierProvider<OptionsSetting, Options>(OptionsSetting.new);
