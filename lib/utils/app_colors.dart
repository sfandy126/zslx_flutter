import 'package:flutter/material.dart';
import 'package:zslx_flutter/extensions/color_extensions.dart';

/// 颜色工具类, 通用颜色全部放在此处，仅有单个页面使用的颜色放在对应页面中
class AppColors {
  AppColors._();
  static const practiceInk = Color(0xff203c59);
  static const practiceMuted = Color(0xff6b829e);
  static const practiceStudy = Color(0xff00877b);
  static const practiceHintBackground = Color(0xfff0faf9);
  static const practiceHintText = Color(0xff1d6f6d);
  static const practiceBlue = Color(0xff1864f6);
  static const practiceGold = Color(0xffffd450);
  static const practiceCream = Color(0xfffff8bc);
  static const practiceBrown = Color(0xff563507);
  static const practicePink = Color(0xfffa5580);
  static const practiceRose = Color(0xffffe9ef);

  /// 主色系 等同于 Theme.of(context).primaryColor
  static final Color theme = HexColor.fromHex('#287AF1');

  /// 资讯一级分类选中指示线
  static const Color articleCategoryIndicator = Color(0xFF239ED9);

  /// 浅主色系
  static final Color lightTheme = HexColor.fromHex('#EFF9FE');

  static const Color lightSkyBlue = Color(0xFFDDF2FC);
  static const Color blueWhite = Color(0xFFF3F7FD);
  static const Color paleBlue = Color(0xFFD9E9F6);
  static const Color liveTagMint = Color(0xFFE0F6EF);
  static const Color liveTagPurple = Color(0xFF8254C8);
  static const Color liveTagLavender = Color(0xFFF0E8FC);
  static const Color liveCoverBackground = Color(0xFFF8FAFD);
  static const Color liveCoverBorder = Color(0xFFF1F4F9);
  static const Color liveEntryArrow = Color(0xFFF69D47);
  static const Color liveCardBorder = Color(0xFFE5EDF3);
  static const Color liveWaveform = Color(0xFFF98A60);
  static const Color livePanelTitle = Color(0xFF23496B);
  static const Color livePanelStart = Color(0xFFFFFFFF);
  static const Color livePanelEnd = Color(0xFFF1F9FE);
  static const Color livePanelArc = Color(0xFFF0F8FD);
  static const Color livePanelArcCenter = Color(0xFFF6FCFE);
  static const Color liveIconBackground = Color(0xFFFFEFE6);
  static const Color liveIconBorder = Color(0xFFFFD0BB);
  static const Color coralOrange = Color(0xFFE85F3D);
  static const Color seaGreen = Color(0xFF329879);
  static const Color startTitle = Color(0xFF204961);
  static const Color startDivider = Color(0xFFC9A66E);
  static const Color startCaption = Color(0xFF557B92);
  static const Color goldenOrange = Color(0xFFDC8D22);
  static const Color paleOrange = Color(0xFFFFF4DC);

  /// 导航栏颜色、分类颜色、大标题颜色
  static const Color bigTitle = Color(0xFF102D50);

  /// 标题色
  static final Color title = HexColor.fromHex('#18181B');

  /// 内容色、子标题色
  static final Color content = HexColor.fromHex('#808080');

  /// 红色
  static final Color red = HexColor.fromHex('#FF1E1E');

  /// 绿色（收入金额）
  static final Color green = HexColor.fromHex('#2ED425');

  /// 价格颜色
  static final Color price = HexColor.fromHex('#E49E2C');

  /// 线条颜色
  static final Color line = HexColor.fromHex('#F8F8F8');

  /// 背景色
  static final Color background = HexColor.fromHex('#F5F4F1');

  /// 白色
  static final Color white = HexColor.fromHex('#FFFFFF');

  /// 黑色
  static final Color black = HexColor.fromHex('#000000');

  /// 透明色,对应clear
  static final Color transparent = Colors.transparent;

  /// #AAAAAA
  static final Color grayAAA = HexColor.fromHex('#AAAAAA');

  /// 边框灰 #E5E7EB
  static final Color border = HexColor.fromHex('#E5E7EB');

  /// 深蓝色，与主色系组成渐变
  static final Color deepTheme = HexColor.fromHex('#1A6FE5');

  /// 警告提示背景色
  static final Color warningBackground = HexColor.fromHex('#FFFBEB');

  /// 警告提示边框色
  static final Color warningBorder = HexColor.fromHex('#FBBF24');

  /// 警告提示标题色
  static final Color warningTitle = HexColor.fromHex('#B45309');

  /// 警告提示内容色
  static final Color warningContent = HexColor.fromHex('#92400E');

  /// 课程封面上的课类型标签颜色
  static final Color courseTag = HexColor.fromHex('#2868B2');
}
