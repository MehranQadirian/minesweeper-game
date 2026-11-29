import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Touch "flag mode": when on, a tap places/removes a flag and a long press
/// reveals. Gives a reliable way to flag that does not depend on press timing.
class FlagMode extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;

  // ignore: use_setters_to_change_properties
  void set(bool value) => state = value;
}

final flagModeProvider = NotifierProvider<FlagMode, bool>(FlagMode.new);

/// How long a finger must stay down to count as a long press. The cell shows a
/// filling ring for exactly this long, so the user can see when it will fire.
const Duration kLongPressDelay = Duration(milliseconds: 450);

/// Cell currently under a finger / mouse button (for press feedback), or null.
/// [touch] is true for finger/stylus (those get the long-press ring).
typedef PressedInfo = ({int index, bool touch});

class PressedCell extends Notifier<PressedInfo?> {
  @override
  PressedInfo? build() => null;

  // ignore: use_setters_to_change_properties
  void set(PressedInfo? value) => state = value;
}

final pressedCellProvider = NotifierProvider<PressedCell, PressedInfo?>(
  PressedCell.new,
);
