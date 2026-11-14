import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where [finder] sits in a depth-first walk of the element tree. In a Stack
/// a later child is painted later, so a larger index is painted above.
int paintIndex(Finder finder) {
  final target = finder.evaluate().single;
  var index = 0;
  var found = -1;
  void walk(Element e) {
    if (identical(e, target)) found = index;
    index++;
    e.visitChildren(walk);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(walk);
  return found;
}

/// True when [upper] is painted after (above) [lower].
bool paintsAbove(Finder upper, Finder lower) =>
    paintIndex(upper) > paintIndex(lower);
