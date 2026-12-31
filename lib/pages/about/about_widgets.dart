import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/utils/apple_design.dart';

IconData _adaptiveIcon(BuildContext context, IconData fallback) {
  if (!usesAppleDesign(context)) return fallback;
  return switch (fallback) {
    Icons.code_rounded => CupertinoIcons.doc_plaintext,
    Icons.language_rounded => CupertinoIcons.globe,
    Icons.bug_report_rounded => CupertinoIcons.exclamationmark_circle_fill,
    Icons.forum_rounded => CupertinoIcons.paperplane_fill,
    Icons.handshake_outlined => CupertinoIcons.hand_raised,
    Icons.favorite_outline_rounded => CupertinoIcons.heart,
    Icons.description_outlined => CupertinoIcons.doc_text,
    Icons.update_rounded => CupertinoIcons.arrow_2_circlepath,
    Icons.people_outline_rounded => CupertinoIcons.person_2,
    Icons.brush_rounded => CupertinoIcons.paintbrush,
    Icons.menu_book_rounded => CupertinoIcons.book,
    Icons.subtitles_rounded => CupertinoIcons.text_quote,
    Icons.image_search_rounded => CupertinoIcons.photo,
    Icons.play_circle_outline_rounded => CupertinoIcons.play_circle,
    Icons.auto_awesome_rounded => CupertinoIcons.sparkles,
    Icons.video_settings_rounded => CupertinoIcons.film,
    Icons.balance_rounded => CupertinoIcons.slider_horizontal_3,
    Icons.flutter_dash_rounded => CupertinoIcons.flag,
    Icons.sync_rounded => CupertinoIcons.arrow_2_circlepath,
    Icons.account_tree_rounded => CupertinoIcons.arrow_branch,
    Icons.storage_rounded => CupertinoIcons.tray_full,
    _ => fallback,
  };
}

void _showMessage(BuildContext context, String message) {
  KazumiDialog.showToast(context: context, message: message);
}

Future<void> openAboutLink(BuildContext context, String url) async {
  try {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}
  if (context.mounted) _showMessage(context, '无法打开链接，请稍后重试');
}

class AboutContent extends StatelessWidget {
  const AboutContent({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      );
}

class AboutLinkTile extends StatelessWidget {
  const AboutLinkTile({
    super.key,
    required this.icon,
    required this.title,
    required String url,
    this.subtitle,
  })  : _url = url,
        _route = null;

  const AboutLinkTile.route({
    super.key,
    required this.icon,
    required this.title,
    required String route,
    this.subtitle,
  })  : _route = route,
        _url = null;

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? _url;
  final String? _route;

  @override
  Widget build(BuildContext context) => Semantics(
        link: _url != null,
        child: SettingsCategoryTile(
          icon: _adaptiveIcon(context, icon),
          title: title,
          description: subtitle,
          external: _url != null,
          onTap: () => _url != null
              ? openAboutLink(context, _url)
              : context.pushNamed(_route!),
        ),
      );
}

class CheckUpdateButton extends StatefulWidget {
  const CheckUpdateButton({super.key, required this.onCheckUpdate});

  final Future<bool> Function() onCheckUpdate;

  @override
  State<CheckUpdateButton> createState() => _CheckUpdateButtonState();
}

class _CheckUpdateButtonState extends State<CheckUpdateButton> {
  bool _checking = false;

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      await widget.onCheckUpdate();
    } catch (_) {
      if (mounted) _showMessage(context, '检查更新失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => StateActionButton(
        onPressed: _checking ? null : _check,
        text: _checking ? '正在检查…' : '检查更新',
        reserveText: '正在检查…',
        icon: _adaptiveIcon(context, Icons.update_rounded),
      );
}
