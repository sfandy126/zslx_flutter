// 下载对应的数据模型
// 课程-直播回放，转成该数据类型
// 课程-录播视频，转成该数据类型

enum CacheType {
  video, // 录播视频
  playback, // 直播回放
}

/// 下载状态及其统一展示资源。
enum CacheState {
  ready('assets/images/course/cache_ready.svg', '开始下载'),
  waiting('assets/images/course/cache_ready.svg', '等待下载'),
  downloading('assets/images/course/cache_downloading.svg', '下载中'),
  paused('assets/images/course/cache_ready.svg', '已暂停，点击继续'),
  failed('assets/images/course/cache_failed.svg', '下载失败，点击重试'),
  completed('assets/images/course/cache_completed.svg', '下载完成，点击播放');

  const CacheState(this.icon, this.label);

  /// SVG 资源路径，使用 SvgPicture.asset(state.icon) 展示。
  final String icon;
  final String label;
}

class CacheData {
  final CacheType cacheType;
  final String? userId; // 下载所属 user_id
  final String? courseId; // 所属课程id
  final String? sectionCourseId; // 节来源课程id，供下载和播放接口使用
  final String? courseName; // 课程名称
  final String? courseType; // 课程类型
  final String? chaptId; // 章id
  final String? chaptName; // 章名称
  final String? bjyIdentifier; // 直播回放时，bjyIdentifier为直播间标识符
  final String? historyCheck; // 直播回放下载校验参数
  final String id; // 节id
  final String type; // 节类型
  final String name; // 节名称
  final String? url; // 节视频地址
  final String? cover; // 封面
  final String? localPath; // 本地缓存路径

  CacheData({
    required this.cacheType,
    this.userId,
    this.courseId,
    this.sectionCourseId,
    this.courseName,
    this.courseType,
    this.chaptId,
    this.chaptName,
    this.bjyIdentifier,
    required this.id,
    required this.type,
    required this.name,
    this.url,
    this.cover,
    this.localPath,
    this.historyCheck,
  });

  CacheData copyWith({
    String? url,
    String? localPath,
    String? bjyIdentifier,
    String? userId,
  }) => CacheData(
    cacheType: cacheType,
    userId: userId ?? this.userId,
    historyCheck: historyCheck,
    courseId: courseId,
    sectionCourseId: sectionCourseId,
    courseName: courseName,
    courseType: courseType,
    chaptId: chaptId,
    chaptName: chaptName,
    bjyIdentifier: bjyIdentifier ?? this.bjyIdentifier,
    id: id,
    type: type,
    name: name,
    url: url ?? this.url,
    cover: cover,
    localPath: localPath ?? this.localPath,
  );

  Map<String, dynamic> toJson() => {
    'cacheType': cacheType.name,
    'user_id': userId,
    'historyCheck': historyCheck,
    'courseId': courseId,
    'sectionCourseId': sectionCourseId,
    'courseName': courseName,
    'courseType': courseType,
    'chaptId': chaptId,
    'chaptName': chaptName,
    'bjyIdentifier': bjyIdentifier,
    'id': id,
    'type': type,
    'name': name,
    'url': url,
    'cover': cover,
    'localPath': localPath,
  };

  factory CacheData.fromJson(Map<String, dynamic> json) => CacheData(
    cacheType: json['cacheType'] == 'playback'
        ? CacheType.playback
        : CacheType.video,
    userId: json['user_id']?.toString(),
    historyCheck: json['historyCheck'] as String?,
    courseId: json['courseId'] as String?,
    sectionCourseId: json['sectionCourseId'] as String?,
    courseName: json['courseName'] as String?,
    courseType: json['courseType'] as String?,
    chaptId: json['chaptId'] as String?,
    chaptName: json['chaptName'] as String?,
    bjyIdentifier: json['bjyIdentifier'] as String?,
    id: json['id'] as String,
    type: json['type'] as String,
    name: json['name'] as String,
    url: json['url'] as String?,
    cover: json['cover'] as String?,
    localPath: json['localPath'] as String?,
  );

  /// 使用节的来源课程保持任务标识稳定，修正所属课程信息不会改变旧任务标识。
  String get prid =>
      '${type.isEmpty ? courseType ?? '' : type}_${sectionCourseId ?? courseId ?? ''}_$id';

  String get courseKey =>
      '${courseType?.trim() ?? ''}|${courseId?.trim() ?? ''}';
}
