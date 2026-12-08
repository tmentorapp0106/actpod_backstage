import 'package:actpod_studio/app/app_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'switching pages keeps the shell and updates selected navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(
        initialLocation: '/statistics',
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppScaffold(
              title: '後台',
              location: state.uri.toString(),
              child: child,
            ),
            routes: [
              GoRoute(
                path: '/statistics',
                pageBuilder: (context, state) => NoTransitionPage(
                  key: state.pageKey,
                  child: const AppScaffold(title: '內容', child: Text('統計內容')),
                ),
              ),
              GoRoute(
                path: '/withdraws',
                pageBuilder: (context, state) => NoTransitionPage(
                  key: state.pageKey,
                  child: const AppScaffold(title: '內容', child: Text('提領內容')),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();
      expect(find.text('統計內容'), findsOneWidget);
      final sidebarElement = tester.element(find.text('統計總覽'));
      await tester.tap(find.text('提領'));
      await tester.pumpAndSettle();
      expect(find.text('提領內容'), findsOneWidget);
      expect(tester.element(find.text('統計總覽')), same(sidebarElement));
      expect(find.byType(Scaffold), findsOneWidget);
    },
  );
}
