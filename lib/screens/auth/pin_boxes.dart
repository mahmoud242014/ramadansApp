import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/brand.dart';

/// The six-box PIN entry the site's modal uses.
///
/// One real field sits behind the boxes: that keeps paste, backspace and the
/// system's SMS one-time-code autofill working, which six separate fields break.
class PinBoxes extends StatefulWidget {
  const PinBoxes({
    super.key,
    required this.controller,
    this.length = 6,
    this.autofocus = false,
    this.onCompleted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final int length;
  final bool autofocus;
  final ValueChanged<String>? onCompleted;
  final bool enabled;

  @override
  State<PinBoxes> createState() => _PinBoxesState();
}

class _PinBoxesState extends State<PinBoxes> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_rebuild);
    _focus.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    _focus.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.text;
    final activeIndex = value.length.clamp(0, widget.length - 1);
    return Semantics(
      label: 'PIN',
      child: Stack(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(widget.length, (index) {
                final filled = index < value.length;
                final focused = _focus.hasFocus &&
                    index == activeIndex &&
                    value.length < widget.length;
                return Container(
                  width: 46,
                  height: 54,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Brand.field,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: focused
                          ? Brand.gold
                          : filled
                              ? Brand.maroonBright
                              : Brand.line,
                      width: focused ? 2 : 1.6,
                    ),
                    boxShadow: focused
                        ? <BoxShadow>[
                            BoxShadow(
                                color: Brand.gold.withValues(alpha: 0.25),
                                blurRadius: 12)
                          ]
                        : null,
                  ),
                  child: Text(
                    filled ? value[index] : '',
                    style: const TextStyle(
                      fontFamily: Brand.fontFamily,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                );
              }),
            ),
          ),
          Positioned.fill(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              autofocus: widget.autofocus,
              enabled: widget.enabled,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              maxLength: widget.length,
              autofillHints: const <String>[AutofillHints.oneTimeCode],
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.length),
              ],
              style: const TextStyle(color: Colors.transparent, height: 0.01),
              cursorColor: Colors.transparent,
              showCursor: false,
              enableInteractiveSelection: false,
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (text) {
                if (text.length == widget.length) {
                  widget.onCompleted?.call(text);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
