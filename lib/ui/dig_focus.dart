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

/// Up and Down are steering keys when held and direction selectors when tapped.
class DigKeys {
  static const _tap = Duration(milliseconds: 180);
  static const _gap = Duration(milliseconds: 500);
  LogicalKeyboardKey? _held;
  Duration _pressed = Duration.zero;
  Duration _released = Duration.zero;
  LogicalKeyboardKey? _lastTap;
  bool _blast = false;
  int side = 0;

  void clearTaps() {
    side = 0;
    _lastTap = null;
  }

  void reset() {
    clearTaps();
    _held = null;
    _blast = false;
  }

  LogicalKeyboardKey? blockedArrow(Duration now) =>
      _blast || now - _pressed < _tap ? _held : null;

  KeyEventResult handle(
    KeyEvent event,
    Duration now, {
    required VoidCallback onUp,
    required VoidCallback onBlast,
  }) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent && !event.synthesized) onUp();
      return KeyEventResult.handled;
    }
    if (key != LogicalKeyboardKey.arrowDown &&
        key != LogicalKeyboardKey.arrowUp) {
      if (event is KeyDownEvent) clearTaps();
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent && !event.synthesized) {
      side = 0;
      final blast =
          key == LogicalKeyboardKey.arrowDown &&
          HardwareKeyboard.instance.isShiftPressed;
      if (blast) onBlast();
      _blast = blast;
      _held = key;
      _pressed = now;
    } else if (event is KeyUpEvent && key == _held) {
      if (!_blast && !event.synthesized && now - _pressed < _tap) {
        if (key == _lastTap && now - _released <= _gap) {
          side = key == LogicalKeyboardKey.arrowDown ? -1 : 1;
          _lastTap = null;
        } else {
          _lastTap = key;
          _released = now;
        }
      } else {
        clearTaps();
      }
      _held = null;
      _blast = false;
    }
    return KeyEventResult.handled;
  }
}
