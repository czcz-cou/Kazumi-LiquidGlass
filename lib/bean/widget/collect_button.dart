import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/bangumi_item_route.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/pages/collect/collect_controller.dart';
import 'package:kazumi/utils/haptics.dart';

class CollectButton extends StatefulWidget {
  const CollectButton({
    super.key,
    required this.bangumiItem,
    required this.collectController,
  });

  final BangumiItem bangumiItem;
  final CollectController collectController;

  @override
  State<CollectButton> createState() => _CollectButtonState();
}

class _CollectButtonState extends State<CollectButton> {
  CollectController get _collectController => widget.collectController;

  IconData _iconFor(CollectType type) {
    switch (type) {
      case CollectType.none:
        return Icons.favorite_border_rounded;
      case CollectType.wish:
        return Icons.favorite_rounded;
      case CollectType.doing:
        return Icons.play_circle_fill_rounded;
      case CollectType.done:
        return Icons.check_circle_rounded;
      case CollectType.shelved:
        return Icons.inventory_2_rounded;
      case CollectType.dropped:
        return Icons.delete_rounded;
    }
  }

  Future<void> _selectType(CollectType type) async {
    if (type == CollectType.none &&
        _collectController.collectType == CollectType.none) {
      return;
    }
    await _collectController.addCollect(widget.bangumiItem, type.value);
    if (!mounted) return;
    // Commit feedback: a success notification when a show is added to the
    // collection, a lighter tick when it is removed again.
    KazumiHaptics.play(
      type == CollectType.none ? KazumiHaptic.light : KazumiHaptic.success,
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<CollectType>(
      tooltip: '',
      icon: Icon(
        _iconFor(_collectController.collectType),
        color: _collectController.collectType != CollectType.none
            ? Theme.of(context).colorScheme.primary
            : null,
      ),
      onSelected: _selectType,
      itemBuilder: (context) => CollectType.values.map((type) {
        return PopupMenuItem<CollectType>(
          value: type,
          child: Row(
            children: [
              Icon(_iconFor(type)),
              const SizedBox(width: 12),
              Text(type.label),
            ],
          ),
        );
      }).toList(),
    );
  }
}
