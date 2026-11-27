import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:slide_to_act/slide_to_act.dart';
import 'package:wms_app/features/enterprise/presentation/bloc/enterprise_bloc.dart';
import 'package:wms_app/features/enterprise/presentation/bloc/enterprise_event.dart';
import 'package:wms_app/features/enterprise/presentation/bloc/enterprise_state.dart';
import 'package:wms_app/features/enterprise/presentation/widgets/database_selection_bottom_sheet.dart';

class _MockEnterpriseBloc extends MockBloc<EnterpriseEvent, EnterpriseState>
    implements EnterpriseBloc {}

void main() {
  setUpAll(() {
    registerFallbackValue(const SelectDatabaseEvent(database: '', url: ''));
  });

  testWidgets(
      'un segundo envío mientras el sheet se cierra no saca la página de abajo',
      (tester) async {
    final bloc = _MockEnterpriseBloc();
    when(() => bloc.state).thenReturn(const EnterpriseState());

    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => BlocProvider<EnterpriseBloc>.value(
                  value: bloc,
                  child: const DatabaseSelectionBottomSheet(
                    databases: ['db1', 'db2'],
                    url: 'https://x',
                  ),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    final slides = tester.widgetList<SlideAction>(find.byType(SlideAction));
    // Dos deslizamientos seguidos, sin dejar terminar la animación de cierre.
    slides.first.onSubmit!();
    await tester.pump();
    slides.last.onSubmit!();
    await tester.pumpAndSettle();

    verify(() => bloc.add(any())).called(1);
    expect(find.text('abrir'), findsOneWidget,
        reason: 'la página de empresa debe seguir en el stack');
    expect(navKey.currentState!.canPop(), isFalse);
  });
}
