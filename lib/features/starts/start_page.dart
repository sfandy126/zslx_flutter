import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zslx_flutter/router/app_router.dart';
import 'package:zslx_flutter/utils/utils.dart';
import 'package:zslx_flutter/services/bjy_server.dart';
import 'package:zslx_flutter/services/um_server.dart';

class StartPage extends StatefulWidget {
  const StartPage({super.key});

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  static const String _keyFirstStart = 'MD_APP_FIRST';
  late final TapGestureRecognizer _userAgreementRecognizer;
  late final TapGestureRecognizer _privacyPolicyRecognizer;

  @override
  void initState() {
    super.initState();

    _userAgreementRecognizer = TapGestureRecognizer()
      ..onTap = () => _openLegalPage(MDEnv.urlForUser, '用户协议');
    _privacyPolicyRecognizer = TapGestureRecognizer()
      ..onTap = () => _openLegalPage(MDEnv.urlForPrivate, '隐私政策');

    _startLaunch();
  }

  @override
  void dispose() {
    _userAgreementRecognizer.dispose();
    _privacyPolicyRecognizer.dispose();
    super.dispose();
  }

  Future<void> _startLaunch() async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (prefs.getBool(_keyFirstStart) ?? false) {
        await _goToMain();
      } else {
        await _showPrivacyAlert();
      }
    } catch (error) {
      Utils.log('StartPage launch failed: $error');
      if (mounted) MDTotast.error('进入首页失败');
    }
  }

  Future<void> _goToMain() async {
    if (!mounted) return;
    // 隐私政策同意后（含已同意的冷启动）才初始化友盟，并绑定已登录用户
    await UmServer.init();
    UmServer.bindUserId(MDUser.defualt.uid);
    BjyServer.initialize();
    if (!mounted) return;
    AppRouter.goNamed(context, RouterNames.main);
  }

  Future<void> _showPrivacyAlert() async {
    final agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          titlePadding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          title: Text(
            '服务协议',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.title,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.content,
                    height: 1.4,
                  ),
                  children: [
                    const TextSpan(
                      text:
                          '    欢迎使用本应用！为了更好地保护您的个人信息和合法权益，请您在使用我们的产品前，认真阅读并了解',
                    ),
                    TextSpan(
                      text: '《用户协议》',
                      style: TextStyle(
                        color: AppColors.theme,
                        decoration: TextDecoration.none,
                      ),
                      recognizer: _userAgreementRecognizer,
                    ),
                    const TextSpan(text: '和'),
                    TextSpan(
                      text: '《隐私政策》',
                      style: TextStyle(
                        color: AppColors.theme,
                        decoration: TextDecoration.none,
                      ),
                      recognizer: _privacyPolicyRecognizer,
                    ),
                    const TextSpan(text: '的全部内容。\n    本应用将在您同意后，收集必要信息以提供服务。'),
                  ],
                ),
                textAlign: TextAlign.left,
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 38,
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: _denyPrivacy,
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.background,
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          '退出应用',
                          style: TextStyle(
                            color: AppColors.title,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _agreePrivacy,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.theme,
                          elevation: 0,
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          '同意并继续',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && agreed == true) await _goToMain();
  }

  Future<void> _agreePrivacy() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyFirstStart, true);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  void _denyPrivacy() {
    exit(0);
  }

  Future<void> _openLegalPage(String url, String title) async {
    if (!mounted) return;
    await AppRouter.pushNamed<void>(
      context,
      RouterNames.web,
      queryParameters: {'url': url, 'title': title},
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Image(
              image: AssetImage('assets/images/launch/startLandscape.jpg'),
              fit: BoxFit.cover,
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final height = constraints.maxHeight;
                  return Column(
                    children: [
                      const Spacer(flex: 7),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            children: [
                              SvgPicture.asset(
                                'assets/images/home/homeLogo.svg',
                                width: constraints.maxWidth * .5,
                                fit: BoxFit.contain,
                                semanticsLabel: '卓仕遴选',
                              ),
                              SizedBox(height: height * .038),
                              Container(
                                width: 1,
                                height: height * .042,
                                color: AppColors.startDivider,
                              ),
                              SizedBox(height: height * .031),
                              Text(
                                '卓然而立\n仕途可期',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.startTitle,
                                  fontSize: constraints.maxWidth * .072,
                                  height: 1.85,
                                  letterSpacing: constraints.maxWidth * .014,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(height: height * .019),
                              const Text(
                                '专注公务员遴选',
                                style: TextStyle(
                                  color: AppColors.startCaption,
                                  fontSize: 11,
                                  letterSpacing: 4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(flex: 4),
                      SizedBox(height: 48 + height * .028),
                      const Text(
                        '卓仕遴选 · 让学习更有方向',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.startCaption,
                          fontSize: 10,
                          letterSpacing: 2,
                        ),
                      ),
                      SizedBox(height: height * .018),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
