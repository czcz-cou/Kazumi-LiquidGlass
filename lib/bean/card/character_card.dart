import 'package:flutter/material.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/widget/bangumi_avatar.dart';
import 'package:kazumi/modules/characters/character_item.dart';
import 'package:kazumi/pages/info/character_page.dart';
import 'package:kazumi/utils/apple_design.dart';

class CharacterCard extends StatelessWidget {
  const CharacterCard({
    super.key,
    required this.characterItem,
  });

  final CharacterItem characterItem;

  void _open(BuildContext context) {
    showAdaptiveBottomSheet<void>(
      context: context,
      builder: (context) {
        return CharacterPage(
          characterID: characterItem.id,
          characterName: characterItem.name,
          characterRelation: characterItem.relation,
          actorNames: characterItem.actorList
              .map((actor) => actor.name.trim())
              .where((name) => name.isNotEmpty)
              .toSet()
              .toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (usesAppleDesign(context)) {
      final theme = Theme.of(context);
      final design = KazumiDesignTokens.of(context);
      final actor =
          characterItem.actorList.isNotEmpty ? characterItem.actorList[0].name : null;
      return InkWell(
        onTap: () => _open(context),
        overlayColor: KazumiDesignTokens.rowOverlay(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              BangumiAvatar(imageUrl: characterItem.avator.grid),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      characterItem.name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    if (actor != null && actor.isNotEmpty)
                      Text(
                        actor,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: design.secondaryLabel),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                characterItem.relation,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: design.secondaryLabel),
              ),
            ],
          ),
        ),
      );
    }
    return ListTile(
      leading: BangumiAvatar(
        imageUrl: characterItem.avator.grid,
      ),
      title: Text(
        characterItem.name,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
      subtitle: characterItem.actorList.isNotEmpty
          ? Text(characterItem.actorList[0].name)
          : null,
      trailing: Text(characterItem.relation),
      onTap: () => _open(context),
    );
  }
}
