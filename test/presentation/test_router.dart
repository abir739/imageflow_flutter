import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// A route that only shows [text], for the screens around the tested one.
GoRoute stubRoute(String path, String text) => GoRoute(
  path: path,
  builder: (_, _) => Scaffold(body: Text(text)),
);

/// Runs an app with [routes], starting at [start].
Future<GoRouter> pumpRoutes(
  WidgetTester tester,
  List<GoRoute> routes, {
  String start = '/start',
}) async {
  final router = GoRouter(initialLocation: start, routes: routes);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  return router;
}

extension CurrentRoute on GoRouter {
  /// Path and arguments of the screen on top.
  String get path => state.uri.path;
  Object? get arguments => state.extra;
}
