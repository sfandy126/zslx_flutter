import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:provider/provider.dart';

import '/utils/utils.dart';
import 'features/practice/practice_progress.dart';
import 'features/pay/storekit.dart';
import 'router/app_router.dart';
import 'services/history/history_server.dart';
import 'services/um_server.dart';

import 'package:flutter_easyloading/flutter_easyloading.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UmServer.preInit();
  await AppOrientation.configure();
  await AppConfig.init();
  await MDUser.defualt.init();
  await HistoryServer.init();
  await AppConfig.printInfo();
  if (Platform.isIOS) {
    MDStoreKit.configuration();
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      // 取原生显示名称（来自 flavorizr.yaml），Android 最近任务列表展示此标题
      title: AppConfig.appName,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        // 设置app主题颜色，自动影响 Theme.of(context).primaryColor
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.theme),
      ),
      routerConfig: AppRouter.router,
      // 打开第三方页面（如相册选择器）退出后由这里的根区域自动恢复。
      builder: EasyLoading.init(
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: ChangeNotifierProvider.value(
            value: MDUser.defualt,
            child: ChangeNotifierProxyProvider<MDUser, PracticeProgress>(
              create: (_) => PracticeProgress(MDUser.defualt.uid),
              update: (_, user, previous) =>
                  previous != null && previous.uid == user.uid
                  ? previous
                  : PracticeProgress(user.uid),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
