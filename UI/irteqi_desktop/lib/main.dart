import 'dart:ui' show AppExitResponse;

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/api_client.dart';
import 'providers/auth_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/process_providers.dart';
import 'providers/reference_providers.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'utils/app_theme.dart';
import 'utils/navigation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('bs');
  runApp(IrteqiApp(api: ApiClient()));
}

/// Korijen aplikacije: provideri (po jedan za svaki kontroler API-ja), tema i jezik.
class IrteqiApp extends StatefulWidget {
  const IrteqiApp({super.key, required this.api});
  final ApiClient api;

  @override
  State<IrteqiApp> createState() => _IrteqiAppState();
}

class _IrteqiAppState extends State<IrteqiApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;
  late final AuthProvider _auth = AuthProvider(widget.api);
  int? _userId;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    _lifecycle = AppLifecycleListener(onExitRequested: _onExitRequested);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _auth.dispose();
    super.dispose();
  }

  /// Zatvaranje prozora: pita ako postoji pregled koji nije poslan.
  Future<AppExitResponse> _onExitRequested() async {
    final context = _navigatorKey.currentContext;
    final canExit = context == null || !hasUnsavedReview || await confirmDiscardReview(context);
    return canExit ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  /// Poslije prijave otvara početni ekran, a poslije odjave ili isteka prijave ekran za prijavu.
  void _onAuthChanged() {
    final userId = _auth.user?.id;
    if (userId == _userId) return;
    _userId = userId;
    _navigatorKey.currentState?.pushAndRemoveUntil(
      appRoute<void>(userId == null ? const LoginScreen() : const HomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider(lazy: false, create: (_) => NotificationProvider(_auth)),
        ChangeNotifierProvider(create: (_) => UserProvider(api)),
        ChangeNotifierProvider(create: (_) => EnrollmentProvider(api)),
        ChangeNotifierProvider(create: (_) => TeacherProvider(api)),
        ChangeNotifierProvider(create: (_) => StudentProvider(api)),
        ChangeNotifierProvider(create: (_) => MemorizedSegmentProvider(api)),
        ChangeNotifierProvider(create: (_) => PlanProvider(api)),
        ChangeNotifierProvider(create: (_) => PlanTaskProvider(api)),
        ChangeNotifierProvider(create: (_) => SubmissionProvider(api)),
        ChangeNotifierProvider(create: (_) => AppointmentProvider(api)),
        ChangeNotifierProvider(create: (_) => NewsProvider(api)),
        ChangeNotifierProvider(create: (_) => CountryProvider(api)),
        ChangeNotifierProvider(create: (_) => CityProvider(api)),
        ChangeNotifierProvider(create: (_) => LevelProvider(api)),
        ChangeNotifierProvider(create: (_) => MistakeTypeProvider(api)),
        ChangeNotifierProvider(create: (_) => AppointmentTypeProvider(api)),
        ChangeNotifierProvider(create: (_) => ScheduleSlotProvider(api)),
        ChangeNotifierProvider(create: (_) => SurahProvider(api)),
        ChangeNotifierProvider(create: (_) => AyahProvider(api)),
        Provider(create: (_) => DashboardProvider(api)),
        Provider(create: (_) => ReportProvider(api)),
      ],
      child: MaterialApp(
        title: 'Irteqi',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        navigatorKey: _navigatorKey,
        locale: const Locale('bs'),
        supportedLocales: const [Locale('bs'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const LoginScreen(),
      ),
    );
  }
}
