import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nested_scroll_view_plus/nested_scroll_view_plus.dart';

const _expandedHeight = 200.0;
const _collapsed = _expandedHeight - kToolbarHeight;
const _itemExtent = 50.0;

// Windows uses ClampingScrollPhysics and macOS uses BouncingScrollPhysics.
const _desktop = TargetPlatformVariant({
  TargetPlatform.windows,
  TargetPlatform.macOS,
});

const _dragDevices = [PointerDeviceKind.touch, PointerDeviceKind.trackpad];

void main() {
  for (final behavior in OverscrollBehavior.values) {
    group('$behavior', () {
      testWidgets(
        'mouse wheel down collapses the header, then scrolls the body',
        (tester) async {
          final view = await _View.pump(tester, behavior);

          await view.wheel(100);
          expect(view.outer, 100);
          expect(view.inner, 0);

          await view.wheel(100);
          expect(view.outer, _collapsed);
          // The body stops under the pinned app bar.
          expect(view.itemTop(0), kToolbarHeight - view.inner);

          final inner = view.inner;
          await view.wheel(100);
          expect(view.outer, _collapsed);
          expect(view.inner, inner + 100);
        },
        variant: _desktop,
      );

      testWidgets(
        'mouse wheel up scrolls the body back, then expands the header',
        (tester) async {
          final view = await _View.pump(tester, behavior);
          await view.wheel(_collapsed);
          await view.wheel(100);
          expect(view.outer, _collapsed);
          expect(view.inner, 100);

          await view.wheel(-60);
          expect(view.outer, _collapsed);
          expect(view.inner, 40);

          await view.wheel(-100);
          expect(view.outer, _collapsed - 60);
          expect(view.inner, 0);

          await view.wheel(-100);
          expect(view.outer, 0);
          expect(view.inner, 0);

          await view.wheel(-100);
          expect(view.outer, 0);
          expect(view.inner, 0);
          expect(view.itemTop(0), _expandedHeight);
        },
        variant: _desktop,
      );

      testWidgets(
        'mouse wheel keeps its direction after a drag',
        (tester) async {
          final view = await _View.pump(tester, behavior);
          await view.drag(-300, PointerDeviceKind.touch);
          expect(view.outer, _collapsed);
          final inner = view.inner;
          expect(inner, greaterThan(0));

          await view.wheel(50);
          expect(view.outer, _collapsed);
          expect(view.inner, inner + 50);

          await view.wheel(-50);
          expect(view.outer, _collapsed);
          expect(view.inner, inner);
        },
        variant: _desktop,
      );

      for (final kind in _dragDevices) {
        testWidgets(
          '${kind.name} drag moves the header first, then the body',
          (tester) async {
            final view = await _View.pump(tester, behavior);

            await view.drag(-100, kind);
            expect(view.outer, greaterThan(0));
            expect(view.outer, lessThan(_collapsed));
            expect(view.inner, 0);

            await view.drag(-300, kind);
            expect(view.outer, _collapsed);
            expect(view.inner, greaterThan(0));

            final inner = view.inner;
            await view.drag(100, kind);
            expect(view.outer, _collapsed);
            expect(view.inner, lessThan(inner));
            expect(view.inner, greaterThan(0));

            await view.drag(500, kind);
            expect(view.outer, 0);
            expect(view.inner, 0);
          },
          variant: _desktop,
        );
      }
    });
  }
}

class _View {
  _View._(this._tester, this._key);

  final WidgetTester _tester;
  final GlobalKey<NestedScrollViewStatePlus> _key;

  static Future<_View> pump(
    WidgetTester tester,
    OverscrollBehavior behavior,
  ) async {
    final key = GlobalKey<NestedScrollViewStatePlus>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NestedScrollViewPlus(
            key: key,
            overscrollBehavior: behavior,
            headerSliverBuilder: (context, innerScrolled) => [
              const SliverAppBar(
                pinned: true,
                expandedHeight: _expandedHeight,
                title: Text('header'),
              ),
            ],
            body: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFixedExtentList(
                  itemExtent: _itemExtent,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => Text('item $index'),
                    childCount: 100,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return _View._(tester, key);
  }

  double get outer => _key.currentState!.outerController.offset;

  double get inner => _key.currentState!.innerController.offset;

  double itemTop(int index) => _tester.getTopLeft(find.text('item $index')).dy;

  Offset get _center => _tester.getCenter(find.byType(NestedScrollViewPlus));

  Future<void> wheel(double dy) async {
    final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(_center);
    await _tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
    await _tester.pumpAndSettle();
    expect(_tester.takeException(), isNull);
  }

  Future<void> drag(double dy, PointerDeviceKind kind) async {
    await _tester.dragFrom(_center, Offset(0, dy), kind: kind);
    await _tester.pumpAndSettle();
    expect(_tester.takeException(), isNull);
  }
}
