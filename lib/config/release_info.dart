/// 上架与发布相关的可配置信息。
///
/// 反馈邮箱、APP 备案号在拿到正式资料后填入这里并重新出包即可；
/// 留空时设置页「应用信息」卡片会自动隐藏对应行，不会显示占位假数据。
class ReleaseInfo {
  const ReleaseInfo._();

  /// 用户反馈邮箱（点击可复制）。
  static const String feedbackEmail = '1531158512@qq.com';

  /// 工信部 APP 备案号（备案通过后填入，例如「粤B2-XXXXXX号」或商店要求的完整格式）。
  static const String icpRecordNumber = '';
}
