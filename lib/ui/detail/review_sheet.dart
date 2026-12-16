import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../data/models/local_models.dart';
import '../../state/providers.dart';

/// 我的评价编辑面板
class ReviewSheet extends ConsumerStatefulWidget {
  const ReviewSheet({super.key, required this.record});

  final WatchRecord record;

  @override
  ConsumerState<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<ReviewSheet> {
  late int _rate;
  late bool _isPrivate;
  late final TextEditingController _commentController;
  late final TextEditingController _tagController;
  late List<String> _tags;

  @override
  void initState() {
    super.initState();
    _rate = widget.record.myRate;
    _isPrivate = widget.record.isPrivate;
    _commentController = TextEditingController(text: widget.record.myComment);
    _tagController = TextEditingController();
    _tags = List<String>.from(widget.record.myTags);
  }

  @override
  void dispose() {
    _commentController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final tag = raw.trim().replaceAll(' ', '');
    if (tag.isEmpty || _tags.contains(tag)) return;
    setState(() => _tags = [..._tags, tag]);
    _tagController.clear();
  }

  Future<void> _save() async {
    await ref.read(libraryProvider.notifier).updateRecord(
          widget.record.subjectId,
          myRate: _rate,
          myComment: _commentController.text.trim(),
          myTags: _tags,
          isPrivate: _isPrivate,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('我的评价', style: theme.textTheme.titleLarge),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                widget.record.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),

              // 评分
              Row(
                children: [
                  Text('评分', style: theme.textTheme.titleSmall),
                  const Spacer(),
                  Text(
                    _rate == 0 ? '未评分' : '$_rate 分',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 2,
                children: [
                  for (var i = 1; i <= 10; i++)
                    GestureDetector(
                      onTap: () => setState(() => _rate = _rate == i ? 0 : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Icon(
                          i <= _rate
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 28,
                          color: i <= _rate
                              ? const Color(0xFFFFC53D)
                              : theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),

              // 短评
              Text('短评', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _commentController,
                maxLines: 4,
                maxLength: 380,
                decoration: const InputDecoration(
                  hintText: '写点什么…',
                ),
              ),
              const SizedBox(height: 6),

              // 标签
              Text('标签', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tagController,
                      decoration: const InputDecoration(
                        hintText: '添加标签，回车确认',
                      ),
                      onSubmitted: _addTag,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: () => _addTag(_tagController.text),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              if (_tags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in _tags)
                      Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                              child: Text(
                                tag,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: theme.colorScheme.primary,
                              ),
                              onPressed: () =>
                                  setState(() => _tags = _tags..remove(tag)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),

              // 私密
              SwitchListTile(
                value: _isPrivate,
                contentPadding: EdgeInsets.zero,
                title: const Text('仅自己可见'),
                subtitle: const Text('同步到 Bangumi 时标记为私有收藏'),
                onChanged: (v) => setState(() => _isPrivate = v),
              ),
              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('保存'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 状态选择器（供其他页面复用）
class StatusPicker extends StatelessWidget {
  const StatusPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final WatchStatus value;
  final ValueChanged<WatchStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final status in kStatusOrder)
          ChoiceChip(
            label: Text(status.label),
            selected: status == value,
            onSelected: (_) => onChanged(status),
          ),
      ],
    );
  }
}
