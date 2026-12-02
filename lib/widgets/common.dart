/// مكونات واجهة زجاجية مشتركة
library;

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// حاوية زجاجية (Apple frosted glass / Liquid Glass): تعبئة بيضاء
/// شفافة ~10% + بلور + حدّ أبيض 14% + حافة علوية ألمع + ظل ناعم
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.radius = 24,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.10),
                Colors.white.withOpacity(0.06),
              ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: borderColor ?? AppColors.glassBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.40),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              // حافة علوية ألمع (لمعة زجاجية).
              Positioned(
                top: 0,
                left: 18,
                right: 18,
                height: 1,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        AppColors.glassTopEdge,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// بلاطة زجاجية مربعة 48×48 لأيقونة خطّية رفيعة (أسلوب Apple):
/// تعبئة بيضاء 10%، حدّ أبيض 14%، نصف قطر 14، أيقونة 24×24 بداخلها.
class GlassIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const GlassIconTile({
    super.key,
    required this.icon,
    this.color = AppColors.textPrimary,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.glassBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }
}

/// شارة حالة ملونة بنص وأيقونة — تُقرأ من اللون والأيقونة معًا (القسم 15.1)
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// رقم مالي يصعد تدريجيًا إلى قيمته (القسم 15.1)
class AnimatedMoney extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const AnimatedMoney(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.15), end: Offset.zero)
              .animate(anim),
          child: child,
        ),
      ),
      child: Text(text, key: ValueKey(text), style: style),
    );
  }
}

/// ظهور متدرج لعناصر القوائم: انزلاق + تلاشٍ (القسم 15.1).
/// يعمل عند أول ظهور، ويتكرر كلما خرج العنصر من حدود النافذة المرئية للقائمة
/// ثم عاد إليها، في اتجاه التمرير لأسفل أو لأعلى (بدون أي حزمة خارجية).
class StaggeredItem extends StatefulWidget {
  final int index;
  final Widget child;
  const StaggeredItem({super.key, required this.index, required this.child});

  @override
  State<StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  ScrollPosition? _position;
  bool _outside = false;
  bool _checkScheduled = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 420));
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _slide = Tween(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    _play(widget.index);
  }

  void _play(int index) {
    final delay = (index % 8) * 60;
    Future.delayed(Duration(milliseconds: delay), () {
      if (mounted && !_outside) _c.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pos = Scrollable.maybeOf(context)?.position;
    if (!identical(pos, _position)) {
      _position?.removeListener(_onScroll);
      _position = pos;
      _position?.addListener(_onScroll);
    }
  }

  void _onScroll() {
    if (!mounted || _checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (mounted) _checkVisibility();
    });
  }

  /// هل يتقاطع العنصر مع النافذة المرئية للـ Scrollable الأقرب؟
  void _checkVisibility() {
    final scrollable = Scrollable.maybeOf(context);
    final box = context.findRenderObject();
    final viewport = scrollable?.context.findRenderObject();
    if (box is! RenderBox ||
        viewport is! RenderBox ||
        !box.attached ||
        !viewport.attached ||
        !box.hasSize ||
        !viewport.hasSize) {
      return;
    }
    final topLeft = box.localToGlobal(Offset.zero, ancestor: viewport);
    final itemRect = topLeft & box.size;
    final viewRect = Offset.zero & viewport.size;
    final visible = itemRect.overlaps(viewRect);
    if (!visible && !_outside) {
      // خرج من الشاشة: نخفيه فورًا ليُعاد تشغيل الحركة عند عودته
      _outside = true;
      _c.value = 0;
    } else if (visible && _outside) {
      _outside = false;
      _c.value = 0;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_onScroll);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// قائمة قابلة للتمرير كل عناصرها بحركة متدرجة تتكرر عند العودة للشاشة
class StaggeredList extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  const StaggeredList({super.key, required this.children, this.padding});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: padding,
      itemCount: children.length,
      itemBuilder: (ctx, i) => StaggeredItem(index: i, child: children[i]),
    );
  }
}

/// عنوان قسم داخل الشاشات
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 26,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            color: AppColors.accent,
            boxShadow: [
              BoxShadow(
                color: AppColors.accent.withOpacity(0.45),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(text,
            style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                fontFamily: 'Cairo')),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// إشعار سفلي. عند الخطأ: صوت تنبيه + شريط أحمر بالسبب (إجراء غير مسموح)
void showAppSnack(BuildContext context, String message, {bool error = false}) {
  if (error) {
    SystemSound.play(SystemSoundType.alert);
  }
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    duration: Duration(seconds: error ? 5 : 3),
    backgroundColor: error ? const Color(0xFF3B1218) : null,
    content: Row(
      children: [
        Icon(error ? Icons.block_rounded : Icons.check_circle_rounded,
            color: error ? AppColors.danger : AppColors.success),
        const SizedBox(width: 12),
        Expanded(
          child: Text(message,
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  ));
}

/// اختصار: إجراء غير مسموح مع توضيح السبب (صوت + إشعار سفلي)
void showBlocked(BuildContext context, String reason) =>
    showAppSnack(context, reason, error: true);

/// بطاقة زجاجية (Apple frosted glass): تعبئة بيضاء شفافة + حدّ أبيض
/// 14% + حافة علوية ألمع + ظل ناعم، وتنضغط عند اللمس.
/// نفس الواجهة السابقة (Raised3D) حتى لا تتغير أي نقطة استدعاء.
class Raised3D extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color accent;
  const Raised3D({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(22),
    this.radius = 24,
    this.accent = AppColors.accent,
  });

  @override
  State<Raised3D> createState() => _Raised3DState();
}

class _Raised3DState extends State<Raised3D> {
  bool _down = false;
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final lift = _down ? 0.0 : (_hover ? 8.0 : 5.0);
    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
              padding: widget.padding,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.10),
                    Colors.white.withOpacity(0.06),
                  ],
                ),
                border: Border(
                  top: BorderSide(
                      color: Colors.white.withOpacity(0.22), width: 1.2),
                  left: BorderSide(color: Colors.white.withOpacity(0.14)),
                  right: BorderSide(color: Colors.white.withOpacity(0.14)),
                  bottom: BorderSide(color: Colors.black.withOpacity(0.4)),
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.40),
                      blurRadius: 24,
                      offset: Offset(0, lift + 4)),
                  BoxShadow(
                      color: widget.accent.withOpacity(_hover ? 0.20 : 0.10),
                      blurRadius: 24,
                      spreadRadius: -4),
                ],
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
