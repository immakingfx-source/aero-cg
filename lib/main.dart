import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'viewmodels/aircraft_list_viewmodel.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AeroCgApp());
}

/// MVVM: View получает состояние из ViewModel через Provider.
class AeroCgApp extends StatelessWidget {
  const AeroCgApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AircraftListViewModel()),
      ],
      child: MaterialApp(
        title: 'Aero CG',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(),
        home: const HomeScreen(),
      ),
    );
  }
}
