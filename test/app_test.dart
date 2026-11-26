import 'package:busbook/main.dart';
import 'package:busbook/msrtc_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' show SemanticsAction;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final text = FontLoader('Roboto');
    for (final file in ['roboto-regular.ttf', 'roboto-medium.ttf']) {
      text.addFont(
        File(
          'test/fonts/$file',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      );
    }
    await text.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File(
          'test/fonts/materialicons-regular.otf',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      );
    await icons.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<void> mount(WidgetTester tester, {double scale = 1}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await tester.pumpWidget(
      BusBookApp(today: DateTime(2026, 11, 19), search: const TestSearch()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('home preview', (tester) async {
    await mount(tester);
    await expectLater(
      find.byType(Scaffold).first,
      matchesGoldenFile('goldens/home.png'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('journey selection, swap and review preserve details', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('Departure city or stop'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mumbai');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Mumbai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Destination city or stop'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Pune'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Swap departure and destination'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Find buses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find buses'));
    await tester.pumpAndSettle();
    final page = tester.widget<JourneyPage>(find.byType(JourneyPage));
    expect(page.from.name, 'Pune');
    expect(page.to.name, 'Mumbai');
    expect(find.text('AC-SHIVNERI'), findsOneWidget);
    await expectLater(
      find.byType(Scaffold).last,
      matchesGoldenFile('goldens/journey.png'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent searches restore a route in one tap and update recency', (
    tester,
  ) async {
    String item(String from, String to, String date) => jsonEncode({
      'from': {'id': from, 'label': from},
      'to': {'id': to, 'label': to},
      'date': date,
    });
    SharedPreferences.setMockInitialValues({
      'recent_journeys': [
        item('Pune', 'Mumbai', '2026-11-19'),
        item('Nashik', 'Pune', '2026-11-18'),
        item('Mumbai', 'Satara', '2026-11-21'),
      ],
    });
    await mount(tester);
    await tester.ensureVisible(find.text('Nashik to Pune'));
    await tester.pumpAndSettle();
    expect(find.textContaining('original date'), findsOneWidget);
    await tester.tap(find.text('Nashik to Pune'));
    await tester.pumpAndSettle();
    final journey = tester.widget<JourneyPage>(find.byType(JourneyPage));
    expect(journey.from.id, 'Nashik');
    expect(journey.to.id, 'Pune');
    expect(journey.date, DateTime(2026, 11, 19));
    await tester.pageBack();
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('recent_journeys')!;
    expect(saved.length, 3);
    expect(RecentJourney.decode(saved.first).from.id, 'Nashik');
    expect(RecentJourney.decode(saved.first).date, DateTime(2026, 11, 19));
  });

  testWidgets('filters combine and can be cleared', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: JourneyPage(
          from: const BusStop('1', 'Pune'),
          to: const BusStop('2', 'Mumbai'),
          date: DateTime(2026, 11, 19),
          search: const FilterSearch(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 of 2 buses · India Standard Time'), findsOneWidget);
    await tester.tap(find.text('Filter buses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ORDINARY').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Show buses'));
    await tester.tap(find.text('Show buses'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 buses · India Standard Time'), findsOneWidget);
    expect(find.text('ORDINARY'), findsOneWidget);
    expect(find.text('AC-SHIVNERI'), findsNothing);
    await tester.tap(find.text('Filters applied'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Clear filters'));
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show buses'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 2 buses · India Standard Time'), findsOneWidget);
  });

  testWidgets('incomplete journeys cannot continue', (tester) async {
    await mount(tester);
    await tester.ensureVisible(find.text('Find buses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find buses'));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose your departure and destination first'),
      findsOneWidget,
    );
    expect(find.byType(JourneyPage), findsNothing);
  });

  testWidgets('city region is distinct and searches every included stop', (
    tester,
  ) async {
    await tester.pumpWidget(
      BusBookApp(today: DateTime(2026, 11, 19), search: const RegionSearch()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Departure city or stop'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wakad');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Wakad region'), findsOneWidget);
    expect(find.byIcon(Icons.public), findsOneWidget);
    await tester.tap(find.text('Wakad region'));
    await tester.pumpAndSettle();
    expect(find.text('Wakad region'), findsOneWidget);

    final region = BusStop.region('wakad', const [
      BusStop('wakad', 'WAKAD'),
      BusStop('wakad-naka', 'WAKAD NAKA'),
      BusStop('indira', 'INDIRA COLLEGE WAKAD'),
    ]);
    final buses = await const RegionSearch().busesForSelection(
      region,
      const BusStop('mumbai', 'MUMBAI'),
      DateTime(2026, 11, 19),
    );
    expect(buses.map((bus) => bus.fields['boarding']), {
      'WAKAD',
      'WAKAD NAKA',
      'INDIRA COLLEGE WAKAD',
    });
  });

  testWidgets('200 percent text fits all main screens', (tester) async {
    await mount(tester, scale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('My tickets'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Help & settings'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Reduce motion'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reduce motion'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile).last).value,
      isTrue,
    );
  });

  testWidgets('home touch targets and labels meet Flutter guidelines', (
    tester,
  ) async {
    await mount(tester);
    final handle = tester.ensureSemantics();
    final departure = tester.getSemantics(
      find.bySemanticsLabel('From: Departure city or stop'),
    );
    expect(departure.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}

class TestSearch extends MsrtcSearch {
  const TestSearch();
  @override
  Future<List<BusStop>> stops(String query, {required bool origin}) async => [
    BusStop(query, query),
  ];
  @override
  Future<List<BusOption>> buses(
    BusStop from,
    BusStop to,
    DateTime date,
  ) async => const [
    BusOption({
      'id': 'M3429/0',
      'type': 'AC-SHIVNERI',
      'fare': '₹ 590.0',
      'route': 'Pune to Mumbai',
      'boarding': 'Pune',
      'arrival': 'Mumbai',
      'timing': '05:15 - 08:30',
      'duration': '03:15HRS',
      'seats': '39 Seats',
    }),
  ];
}

class FilterSearch extends MsrtcSearch {
  const FilterSearch();
  @override
  Future<List<BusOption>> buses(
    BusStop from,
    BusStop to,
    DateTime date,
  ) async => const [
    BusOption({
      'id': '1',
      'type': 'AC-SHIVNERI',
      'fare': '₹ 590',
      'route': 'Pune to Mumbai',
      'boarding': 'Pune',
      'arrival': 'Mumbai',
      'timing': '05:15 - 08:30',
      'duration': '03:15HRS',
      'seats': '39 Seats',
    }),
    BusOption({
      'id': '2',
      'type': 'ORDINARY',
      'fare': '₹ 400',
      'route': 'Pune to Dadar',
      'boarding': 'Shivajinagar',
      'arrival': 'Dadar',
      'timing': '23:30 - 03:00',
      'duration': '03:30HRS',
      'seats': '10 Seats',
    }),
  ];
}

class RegionSearch extends MsrtcSearch {
  const RegionSearch();

  @override
  Future<List<BusStop>> stops(String query, {required bool origin}) async =>
      const [
        BusStop('wakad', 'WAKAD'),
        BusStop('wakad-naka', 'WAKAD NAKA'),
        BusStop('indira', 'INDIRA COLLEGE WAKAD'),
      ];

  @override
  Future<List<BusOption>> buses(
    BusStop from,
    BusStop to,
    DateTime date,
  ) async => [
    BusOption({
      'id': 'bus-${from.id}',
      'type': 'ORDINARY',
      'fare': '₹200',
      'route': '${from.name} to ${to.name}',
      'boarding': from.name,
      'arrival': to.name,
      'timing': '09:00 - 11:00',
      'duration': '02:00HRS',
      'seats': '20 Seats',
    }),
  ];
}
