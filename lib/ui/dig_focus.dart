import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Wait for release so a Shift shortcut or a drag never adds a second scoop.
class DigFocus extends StatefulWidget {
  const DigFocus({
    required this.onShiftTap,
    required this.onKeyEvent,
    required this.child,
    super.key,
  });

  final VoidCallback onShiftTap;
  final FocusOnKeyEventCallback onKeyEvent;
  final Widget child;

  @override
  State<DigFocus> createState() => _DigFocusState();
}

class _DigFocusState extends State<DigFocus> {
  LogicalKeyboardKey? pending;

  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.shiftLeft &&
        key != LogicalKeyboardKey.shiftRight) {
      pending = null;
      return widget.onKeyEvent(node, event);
    }
    if (event is KeyDownEvent) {
      pending =
          !event.synthesized &&
              HardwareKeyboard.instance.logicalKeysPressed.length == 1
          ? key
          : null;
    } else if (event is KeyUpEvent) {
      final dig = pending == key && !event.synthesized;
      pending = null;
      if (dig) widget.onShiftTap();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: handleKey,
    onFocusChange: (focused) {
      if (!focused) pending = null;
    },
    child: Listener(
      onPointerDown: (_) => pending = null,
      onPointerMove: (_) => pending = null,
      child: widget.child,
    ),
  );
}
