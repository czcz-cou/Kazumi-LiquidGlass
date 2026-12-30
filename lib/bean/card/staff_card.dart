import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/bangumi_avatar.dart';
import 'package:kazumi/modules/staff/staff_item.dart';
import 'package:kazumi/utils/apple_design.dart';

class StaffCard extends StatelessWidget {
  const StaffCard({
    super.key,
    required this.staffFullItem,
  });

  final StaffFullItem staffFullItem;

  @override
  Widget build(BuildContext context) {
    if (usesAppleDesign(context)) {
      final theme = Theme.of(context);
      final design = KazumiDesignTokens.of(context);
      final nameCN = staffFullItem.staff.nameCN;
      final relation = staffFullItem.relations.isNotEmpty
          ? staffFullItem.relations.first
          : '';
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            BangumiAvatar(imageUrl: staffFullItem.staff.images?.grid ?? ''),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    staffFullItem.staff.name,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                  if (nameCN.isNotEmpty)
                    Text(
                      nameCN,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: design.secondaryLabel),
                    ),
                ],
              ),
            ),
            if (relation.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                relation,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: design.secondaryLabel),
              ),
            ],
          ],
        ),
      );
    }
    return ListTile(
      leading: BangumiAvatar(
        imageUrl: staffFullItem.staff.images?.grid ?? '',
      ),
      title: Text(
        staffFullItem.staff.name,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
      subtitle: staffFullItem.staff.nameCN.isNotEmpty
          ? Text(staffFullItem.staff.nameCN)
          : null,
      trailing: Text(staffFullItem.relations.isNotEmpty
          ? staffFullItem.relations.first
          : ''),
    );
  }
}
