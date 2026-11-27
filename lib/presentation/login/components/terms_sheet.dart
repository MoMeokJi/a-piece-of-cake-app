import 'package:cake/config/api_config.dart';
import 'package:cake/domain/model/terms_item.dart';
import 'package:cake/ui/common_components/app_bottom_sheet.dart';
import 'package:cake/ui/common_components/app_button.dart';
import 'package:cake/ui/common_components/app_checkbox.dart';
import 'package:cake/ui/common_components/app_icon.dart';
import 'package:cake/ui/style/app_assets.dart';
import 'package:cake/ui/style/app_dimens.dart';
import 'package:cake/ui/style/color_config.dart';
import 'package:cake/ui/style/text_config.dart';
import 'package:cake/utils/external_links.dart';
import 'package:flutter/material.dart';

/// A-8 약관 동의 바텀시트. 항목은 서버(`GET /auth/terms`)가 준 순서대로 그리고
/// 종류별로 분기하지 않는다. 필수 항목에 모두 동의해야 버튼이 켜진다.
class TermsSheet {
  TermsSheet._();

  /// 동의하면 체크한 항목의 id(선택 항목 포함)를, 닫으면 null을 돌려준다.
  static Future<List<int>?> show(BuildContext context, List<TermsItem> terms) {
    return AppBottomSheet.show<List<int>>(
      context,
      builder: (context) => TermsSheetBody(terms: terms),
    );
  }
}

@visibleForTesting
class TermsSheetBody extends StatefulWidget {
  final List<TermsItem> terms;

  const TermsSheetBody({super.key, required this.terms});

  @override
  State<TermsSheetBody> createState() => _TermsSheetBodyState();
}

class _TermsSheetBodyState extends State<TermsSheetBody> {
  final Set<int> _checked = {};

  bool get _all => widget.terms.every((t) => _checked.contains(t.id));
  bool get _required => widget.terms
      .where((t) => t.required)
      .every((t) => _checked.contains(t.id));

  void _toggleAll(bool value) => setState(() {
    _checked.clear();
    if (value) _checked.addAll(widget.terms.map((t) => t.id));
  });

  void _toggle(TermsItem item, bool value) => setState(() {
    value ? _checked.add(item.id) : _checked.remove(item.id);
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('조각케이크 이용을 위해\n약관에 동의해 주세요', style: TextConfig.titleL),
        const SizedBox(height: 20),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggleAll(!_all),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: ColorConfig.bgSubtle,
              borderRadius: AppRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: [
                AppCheckbox(checked: _all, onChanged: _toggleAll),
                const SizedBox(width: 12),
                Text('전체 동의하기', style: TextConfig.bodyLStrong),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        // 작은 화면에서 넘치면 항목 영역만 스크롤하고 버튼은 화면 안에 남긴다.
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in widget.terms)
                  _TermsItemRow(
                    item: item,
                    checked: _checked.contains(item.id),
                    onChanged: (v) => _toggle(item, v),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label: '동의하고 시작하기',
          enabled: _required,
          onPressed: () => Navigator.of(context).pop([
            for (final item in widget.terms)
              if (_checked.contains(item.id)) item.id,
          ]),
        ),
      ],
    );
  }
}

class _TermsItemRow extends StatelessWidget {
  final TermsItem item;
  final bool checked;
  final ValueChanged<bool> onChanged;

  const _TermsItemRow({
    required this.item,
    required this.checked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final contentPath = item.contentPath;
    // 줄 전체가 체크 영역이다. `>`만 본문 보기.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!checked),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                // 제목이 두 줄이면 체크박스는 첫 줄(줄 높이 24)에 맞춘다.
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: AppCheckbox(
                        checked: checked,
                        onChanged: onChanged,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // 무엇에 동의하는지 다 보여야 하므로 말줄임 없이 줄바꿈한다.
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: item.required ? '[필수]' : '[선택]',
                              style: TextConfig.bodyM.copyWith(
                                color: item.required
                                    ? ColorConfig.textAccent
                                    : ColorConfig.textTertiary,
                              ),
                            ),
                            TextSpan(
                              text: ' ${item.title}',
                              style: TextConfig.bodyM,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (contentPath != null)
              AppIconButton(
                icon: AppIcons.chevronRight,
                iconSize: 18,
                color: ColorConfig.textSecondary,
                semanticLabel: '${item.title} 보기',
                onPressed: () =>
                    ExternalLinks.open('${ApiConfig.baseUrl}$contentPath'),
              )
            else
              const SizedBox(width: 44),
          ],
        ),
      ),
    );
  }
}
