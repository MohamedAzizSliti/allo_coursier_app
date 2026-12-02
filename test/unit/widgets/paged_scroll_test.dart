import 'package:allo_coursier_app/widgets/paged_scroll.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shouldLoadMoreOnScroll is false without attached clients', () {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    expect(shouldLoadMoreOnScroll(scroll), isFalse);
  });
}
