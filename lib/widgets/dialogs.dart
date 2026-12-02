/// حوارات مشتركة: موافقة الأدمن، إدخال نص/مبلغ
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/money.dart';
import '../state/providers.dart';
import 'common.dart';

/// يطلب باسورد الأدمن. يرجع true عند الصحة. الخطأ يُسجَّل ويظهر بصوت وإشعار سفلي.
Future<bool> askAdminApproval(
    BuildContext context, WidgetRef ref, String reason) async {
  final c = TextEditingController();
  final user = ref.read(authProvider).user!;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('موافقة الأدمن'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reason),
          const SizedBox(height: 12),
          TextField(
            controller: c,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'باسورد الأدمن'),
            onSubmitted: (_) => Navigator.pop(ctx, true),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد')),
      ],
    ),
  );
  if (ok != true) return false;
  final valid = await ref.read(settingsRepoProvider).verifyAdminPassword(c.text);
  if (!valid) {
    await ref.read(auditRepoProvider).log(
        actorName: user.displayName,
        actorRole: user.role,
        action: 'admin_approval_failed',
        entity: 'approval',
        details: reason);
    if (context.mounted) {
      showBlocked(context, 'باسورد الأدمن غير صحيح، لم يتم تنفيذ الإجراء');
    }
  }
  return valid;
}

/// يسأل عن نص حر. يرجع null عند الإلغاء.
Future<String?> askText(BuildContext context, String title,
    {String label = '', String initial = ''}) async {
  final c = TextEditingController(text: initial);
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: label)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد')),
      ],
    ),
  );
  return r == true ? c.text.trim() : null;
}

/// يسأل عن مبلغ بالجنيه ويرجع قروشًا. null عند الإلغاء أو إدخال غير صالح.
Future<int?> askMoney(BuildContext context, String title,
    {String label = 'المبلغ (ج.م)', bool allowZero = true}) async {
  final t = await askText(context, title, label: label);
  if (t == null) return null;
  final v = parsePoundsToPiasters(t);
  if (v == null || v < 0 || (!allowZero && v == 0)) {
    if (context.mounted) showBlocked(context, 'المبلغ غير صالح');
    return null;
  }
  return v;
}

Future<bool> confirmDialog(BuildContext context, String title, String body) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم')),
      ],
    ),
  );
  return r == true;
}
