import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

const _visible = 28.0;
const _reach = kMinTouchTarget / 2 - 0.5;

Widget _button(String tooltip, VoidCallback onPressed) => IconButton(
  tooltip: tooltip,
  onPressed: onPressed,
  padding: EdgeInsets.zero,
  style: ButtonStyle.from(
    minimumSize: const Size.square(_visible),
    fixedSize: const Size.square(_visible),
    tapTargetSize: TapTargetSize.shrinkWrap,
  ),
  icon: const GlyphIcon(Glyphs.close, size: 16),
);

/// A 24 dp row, as a card header holds a button taller than itself.
Future<void> _pumpRow(
  WidgetTester tester, {
  required List<Widget> children,
  TargetPlatform? platform,
  Widget? cover,
}) async {
  await tester.pumpWidget(
    TestApp(
      theme: platform == null ? null : ThemeData(platform: platform),
      child: Stack(
        children: [
          Center(
            child: SizedBox(
              height: 24,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final child in children)
                    OverflowBox(
                      fit: OverflowBoxFit.deferToChild,
                      maxHeight: _visible,
                      child: child,
                    ),
                ],
              ),
            ),
          ),
          ?cover,
        ],
      ),
    ),
  );
}

Finder _buttonOf(String tooltip) => find.ancestor(
  of: find.byTooltip(tooltip),
  matching: find.byType(IconButton),
);

void main() {
  testWidgets('a small button takes a finger 44 dp across without growing', (
    tester,
  ) async {
    var taps = 0;
    await _pumpRow(tester, children: [_button('close', () => taps++)]);

    final button = _buttonOf('close');
    expect(tester.getSize(button), const Size.square(_visible));
    final center = tester.getCenter(button);
    for (final offset in const [
      Offset(-_reach, -_reach),
      Offset(_reach, -_reach),
      Offset(-_reach, _reach),
      Offset(_reach, _reach),
    ]) {
      await tester.tapAt(center + offset);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(taps, 4);

    await tester.tapAt(center + const Offset(0, _reach + 1.5));
    await tester.tapAt(center + const Offset(_reach + 1.5, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 4);
  });

  testWidgets('of two buttons side by side the nearer one takes the touch', (
    tester,
  ) async {
    final taps = <String>[];
    await _pumpRow(
      tester,
      children: [
        _button('first', () => taps.add('first')),
        const SizedBox(width: 4),
        _button('second', () => taps.add('second')),
      ],
    );

    final first = tester.getRect(_buttonOf('first'));
    final second = tester.getRect(_buttonOf('second'));
    await tester.tapAt(Offset(first.right + 1, first.center.dy));
    await tester.tapAt(Offset(second.left - 1, second.center.dy));
    await tester.tapAt(Offset(second.center.dx, second.top - 6));
    await tester.pump(const Duration(milliseconds: 300));

    expect(taps, ['first', 'second', 'second']);
  });

  testWidgets('a control under the touch keeps it', (tester) async {
    var slop = 0;
    var neighbour = 0;
    await tester.pumpWidget(
      TestApp(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _button('small', () => slop++),
              IconButton(
                tooltip: 'neighbour',
                onPressed: () => neighbour++,
                icon: const GlyphIcon(Glyphs.check),
              ),
            ],
          ),
        ),
      ),
    );

    final small = tester.getRect(_buttonOf('small'));
    final below = tester.getRect(_buttonOf('neighbour'));
    expect(below.top, small.bottom);
    await tester.tapAt(Offset(small.center.dx, small.bottom + 4));
    await tester.pump(const Duration(milliseconds: 300));

    expect(slop, 0);
    expect(neighbour, 1);
  });

  testWidgets('a desktop pointer gets no more than the button shows', (
    tester,
  ) async {
    var taps = 0;
    await _pumpRow(
      tester,
      platform: TargetPlatform.macOS,
      children: [_button('close', () => taps++)],
    );

    final center = tester.getCenter(_buttonOf('close'));
    await tester.tapAt(center + const Offset(0, 13));
    await tester.tapAt(center + const Offset(16, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 0);

    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 1);
  });

  testWidgets('nothing under a cover is reached through its slop', (
    tester,
  ) async {
    var taps = 0;
    await _pumpRow(
      tester,
      children: [_button('close', () => taps++)],
      cover: const Positioned.fill(
        child: AbsorbPointer(child: SizedBox.expand()),
      ),
    );

    final center = tester.getCenter(_buttonOf('close'));
    await tester.tapAt(center + const Offset(0, 18));
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 0);
  });
}
