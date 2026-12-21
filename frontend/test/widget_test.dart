import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:adaptfit/app.dart';
import 'package:adaptfit/core/api_client.dart';
import 'package:adaptfit/core/responsive.dart';
import 'package:adaptfit/widgets/charts.dart';
import 'package:adaptfit/widgets/common.dart';

ApiClient _offlineApi() => ApiClient(
      baseUrl: 'http://test',
      client: MockClient((req) async => http.Response('{"error":{"message":"nope"}}', 500)),
    );

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('signed-out users see the welcome screen', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(AdaptFitApp(api: _offlineApi()));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('AdaptFit'), findsWidgets);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });

  testWidgets('registration needs one consent tick before Create account works', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(AdaptFitApp(api: _offlineApi()));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Create account'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    FilledButton createButton() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Create account'));
    expect(find.byType(Checkbox), findsOneWidget);
    expect(createButton().onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pump(const Duration(milliseconds: 100));
    expect(createButton().onPressed, isNotNull);
  });

  testWidgets('charts render without errors', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            AnimatedBarChart(values: [4, 8, 6, 12], labels: ['1', '2', '3', '4'], semanticLabel: 'bars'),
            AnimatedLineChart(values: [20, 22.5, 25], labels: ['a', 'b', 'c'], semanticLabel: 'line', unit: ' kg'),
            AnimatedLineChart(values: [20], labels: ['a'], semanticLabel: 'single point'),
            RingProgress(value: 0.6, label: '60%', caption: 'week'),
            CelebrationBurst(),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('60%'), findsOneWidget);
  });

  testWidgets('empty state and primary button behave', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const Expanded(child: EmptyState(icon: Icons.history_rounded, title: 'Nothing here', message: 'Come back later')),
          PrimaryButton(label: 'Go', onPressed: () => taps++),
          const PrimaryButton(label: 'Busy', onPressed: null, loading: true),
        ]),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Nothing here'), findsOneWidget);
    await tester.tap(find.text('Go'));
    expect(taps, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
  testWidgets('a MaxWidth bottom bar does not swallow the body', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        bottomNavigationBar: const MaxWidth(shrinkHeight: true, child: SizedBox(height: 60, child: Text('bar'))),
        body: ListView(children: const [Text('body content')]),
      ),
    ));
    await tester.pump();
    expect(find.text('body content'), findsOneWidget);
    expect(tester.getSize(find.byType(MaxWidth)).height, 60);
  });

  testWidgets('AppLogo keeps its size inside a list that forces full width', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ListView(children: const [AppLogo(size: 64)])),
    ));
    await tester.pump();
    final box = tester.getSize(find.descendant(of: find.byType(AppLogo), matching: find.byType(CustomPaint)).first);
    expect(box.width, 64);
    expect(box.height, 64);
  });
}
