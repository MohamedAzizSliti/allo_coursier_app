import 'package:allo_coursier_app/services/places_api_service.dart';
import 'package:allo_coursier_app/services/supabase_rest.dart';
import 'package:allo_coursier_app/widgets/ville_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SupabaseRest _mockSupabase() {
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test/rest/v1'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path == '/helpdesk_ticket_category') {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: [
                {
                  'id': 3740,
                  'name': {'fr_FR': 'Zaghouan'},
                  'tarif': 8,
                  'active': true,
                },
              ],
            ),
          );
          return;
        }
        if (options.path == '/secteur') {
          handler.resolve(
            Response(requestOptions: options, statusCode: 200, data: []),
          );
          return;
        }
        if (options.path == '/ville') {
          final offset = options.queryParameters['offset'] as int? ?? 0;
          final limit = (options.queryParameters['limit'] as int?) ?? 25;
          final remaining = 60 - offset;
          final count = remaining < 0
              ? 0
              : (remaining < limit ? remaining : limit);
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              headers: Headers.fromMap({
                'content-range': [
                  count == 0 ? '*/60' : '$offset-${offset + count - 1}/60',
                ],
              }),
              data: [
                for (var i = 0; i < count; i++)
                  {
                    'id': offset + i + 1,
                    'name': 'Place ${offset + i + 1}',
                    'category_id': 3740,
                    'secteurs_id': null,
                    'ordre': offset + i + 1,
                  },
              ],
            ),
          );
          return;
        }
        handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: []),
        );
      },
    ),
  );
  return SupabaseRest(dio: dio, accessToken: () async => 'tok');
}

Future<void> _pickZaghouan(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Zaghouan').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('picking a gouvernorat lists every place in the ville field',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VillePicker(
            api: PlacesApiService(supabase: _mockSupabase()),
            value: null,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _pickZaghouan(tester);

    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('autres villes'), findsNothing);
    expect(find.textContaining('مدن أخرى'), findsNothing);

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    expect(find.text('Place 1'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Place 51'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Place 51'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Place 60'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Place 60'), findsWidgets);
  });

  testWidgets('typing in the ville field filters the list dynamically',
      (tester) async {
    PickedVille? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VillePicker(
            api: PlacesApiService(supabase: _mockSupabase()),
            value: null,
            onChanged: (place) => picked = place,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _pickZaghouan(tester);

    await tester.enterText(find.byType(TextField), 'Place 60');
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Place 60'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Place 1'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, 'Place 60'));
    await tester.pumpAndSettle();
    expect(picked?.ville, 'Place 60');
    expect(picked?.villeId, '60');
  });

  testWidgets('editing a selected place keeps the gouvernorat and typed text',
      (tester) async {
    PickedVille? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return VillePicker(
                api: PlacesApiService(supabase: _mockSupabase()),
                value: picked,
                onChanged: (place) => setState(() => picked = place),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _pickZaghouan(tester);

    await tester.enterText(find.byType(TextField), 'Place 60');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Place 60'));
    await tester.pumpAndSettle();
    expect(picked?.villeId, '60');

    await tester.enterText(find.byType(TextField), 'Place 6');
    await tester.pumpAndSettle();

    expect(find.text('Zaghouan'), findsWidgets);
    expect(find.widgetWithText(TextField, 'Place 6'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Place 60'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Place 1'), findsNothing);
    expect(picked?.villeId ?? '', isEmpty);
  });

  testWidgets('an already selected place still lists every place', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VillePicker(
            api: PlacesApiService(supabase: _mockSupabase()),
            value: const PickedVille(
              categoryId: '3740',
              villeId: '5',
              gouvernorat: 'Zaghouan',
              ville: 'Place 5',
              tarif: 8,
            ),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Place 5'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Place 1'),
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Place 1'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Place 60'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Place 60'), findsWidgets);
  });
}
