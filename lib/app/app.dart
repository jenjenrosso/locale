import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_config.dart';
import '../core/constants/app_strings.dart';
import '../core/notifications/notification_service.dart';
import '../core/widgets/brand_splash_overlay.dart';
import '../core/widgets/setup_required_screen.dart';
import 'app_mode_provider.dart';
import 'router.dart';
import 'theme.dart';

class LocaleApp extends ConsumerStatefulWidget {
  const LocaleApp({super.key});

  @override
  ConsumerState<LocaleApp> createState() => _LocaleAppState();
}

class _LocaleAppState extends ConsumerState<LocaleApp> {
  StreamSubscription<String>? _notifTapSub;

  @override
  void initState() {
    super.initState();
    if (AppConfig.isSupabaseConfigured) {
      _notifTapSub =
          ref.read(notificationServiceProvider).postTapStream.listen((postId) {
        ref.read(appRouterProvider).push('/post/$postId');
      });
    }
  }

  @override
  void dispose() {
    _notifTapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.isSupabaseConfigured) {
      return MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.individual(),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const SetupRequiredScreen(),
      );
    }

    final router = ref.watch(appRouterProvider);
    final appMode = ref.watch(effectiveAppModeProvider);

    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: switch (appMode) {
        AppMode.individual => AppTheme.individual(),
        AppMode.business => AppTheme.business(),
        AppMode.admin => AppTheme.admin(),
      },
      routerConfig: router,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        return BrandSplashOverlay(child: child ?? const SizedBox.shrink());
      },
    );
  }
}
