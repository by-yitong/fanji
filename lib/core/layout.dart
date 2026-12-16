/// 首页布局
enum HomeLayout {
  poster('大海报', 2, '一屏两部，封面最大'),
  standard('标准', 3, '封面与信息均衡'),
  compact('紧凑', 4, '一屏能看更多'),
  list('列表', 1, '横向卡片，信息最全');

  const HomeLayout(this.label, this.columns, this.description);

  final String label;

  /// 网格列数（列表布局为 1）
  final int columns;

  final String description;

  bool get isList => this == HomeLayout.list;

  HomeLayout get next =>
      HomeLayout.values[(index + 1) % HomeLayout.values.length];

  static HomeLayout fromName(String? name) {
    return HomeLayout.values.firstWhere(
      (e) => e.name == name,
      orElse: () => HomeLayout.standard,
    );
  }

  /// 兼容旧版本存储的列数
  static HomeLayout fromColumns(int? columns) {
    switch (columns) {
      case 2:
        return HomeLayout.poster;
      case 4:
        return HomeLayout.compact;
      default:
        return HomeLayout.standard;
    }
  }
}
