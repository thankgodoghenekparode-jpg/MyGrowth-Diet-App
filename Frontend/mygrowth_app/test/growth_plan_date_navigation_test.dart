import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mygrowth_app/core/models/programme_models.dart';
import 'package:mygrowth_app/core/content/daily_affirmations.dart';
import 'package:mygrowth_app/features/programme/growth_plan_screen.dart';
import 'package:mygrowth_app/features/programme/programme_providers.dart';

void main() {
  const programme = AnnualProgramme(
    id: 'programme-2027',
    title: 'Growth Diet Plan 2027',
    year: 2027,
    ministryName: 'Test Ministry',
    status: 'PUBLISHED',
  );

  testWidgets('daily affirmations move one day with arrows and swipes', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProgrammeProvider.overrideWith((ref) async => programme),
          programmeYearsProvider.overrideWith((ref) async => [programme]),
          monthlyPlanProvider.overrideWith((ref, key) async => null),
          dailyAffirmationProvider.overrideWith(
            (ref, date) async => 'Affirmation for $date',
          ),
        ],
        child: const MaterialApp(home: GrowthPlanScreen(showAppBar: false)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jan'));
    await tester.pumpAndSettle();

    final affirmationCard = find.text('Daily Affirmation');
    await tester.scrollUntilVisible(
      affirmationCard,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(affirmationCard);
    await tester.pumpAndSettle();

    expect(find.text('Friday, 1 January'), findsOneWidget);
    await tester.tap(find.byTooltip('Next date'));
    await tester.pumpAndSettle();
    expect(find.text('Saturday, 2 January'), findsOneWidget);

    await tester.drag(
      find.text('Affirmation for 2027-01-02'),
      const Offset(-220, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sunday, 3 January'), findsOneWidget);
  });
}
