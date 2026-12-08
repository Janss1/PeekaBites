import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A scrollable, centred content column used by every screen.
///
/// Keeping a single max-width column gives the mobile layout the calm,
/// editorial feel of the UX Pilot reference on wide windows and tablets.
class PbScrollBody extends StatelessWidget {
  const PbScrollBody({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 28),
    this.onRefresh,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ],
    );
    final refresh = onRefresh;
    if (refresh == null) return list;
    return RefreshIndicator(onRefresh: refresh, child: list);
  }
}

/// A pushed page with the PeekaBites top bar and cream background.
class PbPageScaffold extends StatelessWidget {
  const PbPageScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
    this.showBack = true,
    this.bottomBar,
    this.onRefresh,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showBack;
  final List<Widget> children;
  final Widget? bottomBar;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PbTopBar(
              title: title,
              subtitle: subtitle,
              trailing: trailing,
              showBack: showBack,
            ),
            Expanded(
              child: PbScrollBody(onRefresh: onRefresh, children: children),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottomBar,
    );
  }
}

class PbTopBar extends StatelessWidget {
  const PbTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showBack = true,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showBack) ...[
            PbCircleIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppText.pageTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: AppText.muted),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}

class PbCircleIconButton extends StatelessWidget {
  const PbCircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: AppColors.surface,
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.45, color: AppColors.primary),
        ),
      ),
    );
    final label = tooltip;
    return label == null ? button : Tooltip(message: label, child: button);
  }
}

/// A pinned bottom action area with the same hairline as the reference.
class PbBottomAction extends StatelessWidget {
  const PbBottomAction({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 12),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: padding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class PbBottomNav extends StatelessWidget {
  const PbBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              _item(
                index: 0,
                slug: 'home',
                label: 'Home',
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
              ),
              _item(
                index: 1,
                slug: 'ideas',
                label: 'Ideas',
                icon: Icons.eco_outlined,
                selectedIcon: Icons.eco_rounded,
              ),
              _scanItem(),
              _item(
                index: 3,
                slug: 'nearby',
                label: 'Nearby',
                icon: Icons.place_outlined,
                selectedIcon: Icons.place_rounded,
              ),
              _item(
                index: 4,
                slug: 'profile',
                label: 'Profile',
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item({
    required int index,
    required String slug,
    required String label,
    required IconData icon,
    required IconData selectedIcon,
  }) {
    final selected = selectedIndex == index;
    return Expanded(
      child: InkWell(
        key: Key('nav-$slug'),
        onTap: () => onSelected(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? selectedIcon : icon,
              size: 23,
              color: selected ? AppColors.primary : AppColors.faint,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: AppText.small.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primary : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scanItem() {
    final selected = selectedIndex == 2;
    return Expanded(
      child: InkWell(
        key: const Key('nav-scan'),
        onTap: () => onSelected(2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.photo_camera_outlined,
                color: Colors.white,
                size: 23,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'Scan',
              style: AppText.small.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primary : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PbPrimaryButton extends StatelessWidget {
  const PbPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 52,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final foreground = foregroundColor ?? Colors.white;
    final content = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );
    return SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: backgroundColor == null
            ? null
            : FilledButton.styleFrom(
                backgroundColor: backgroundColor,
                foregroundColor: foreground,
              ),
        child: content,
      ),
    );
  }
}

class PbSecondaryButton extends StatelessWidget {
  const PbSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 50,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: foregroundColor == null
            ? null
            : OutlinedButton.styleFrom(
                foregroundColor: foregroundColor,
                side: BorderSide(
                  color: foregroundColor!.withValues(alpha: 0.35),
                ),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

class PbTextLink extends StatelessWidget {
  const PbTextLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 6)],
          Text(
            label,
            style: AppText.body.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class PbSurface extends StatelessWidget {
  const PbSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.surface,
    this.radius = 20,
    this.borderColor = AppColors.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class PbDivider extends StatelessWidget {
  const PbDivider({super.key, this.indent = 0, this.endIndent = 0});

  final double indent;
  final double endIndent;

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: AppColors.border,
    indent: indent,
    endIndent: endIndent,
  );
}

class PbSectionHeader extends StatelessWidget {
  const PbSectionHeader({super.key, required this.label, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label.toUpperCase(), style: AppText.label)),
        ?trailing,
      ],
    );
  }
}

class PbMetricRow extends StatelessWidget {
  const PbMetricRow({
    required this.calories,
    required this.protein,
    required this.carbohydrates,
    required this.fat,
    this.calorieLabel = 'calories',
    super.key,
  });

  final double calories;
  final double protein;
  final double carbohydrates;
  final double fat;
  final String calorieLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatNumber(calories),
                  style: AppText.metric,
                  maxLines: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                calorieLabel,
                style: AppText.small,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const _MetricDivider(),
        Expanded(
          flex: 3,
          child: PbMacroMetric(label: 'Protein', value: protein),
        ),
        const _MetricDivider(),
        Expanded(
          flex: 3,
          child: PbMacroMetric(label: 'Carbs', value: carbohydrates),
        ),
        const _MetricDivider(),
        Expanded(
          flex: 3,
          child: PbMacroMetric(label: 'Fat', value: fat),
        ),
      ],
    );
  }
}

class PbMacroMetric extends StatelessWidget {
  const PbMacroMetric({super.key, required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${formatNumber(value)}g',
              style: AppText.metricSmall,
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: AppText.small,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 34,
    margin: const EdgeInsets.only(bottom: 2),
    color: AppColors.border,
  );
}

class PbMealThumb extends StatelessWidget {
  const PbMealThumb({
    super.key,
    this.icon = Icons.restaurant_outlined,
    this.size = 54,
    this.photo,
  });

  final IconData icon;
  final double size;

  /// Optional local meal photo. Falls back to [icon] when it is missing.
  final Future<File?>? photo;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.26);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: size,
        height: size,
        color: AppColors.primarySoft,
        child: photo == null
            ? _iconContent()
            : FutureBuilder<File?>(
                future: photo,
                builder: (context, snapshot) {
                  final file = snapshot.data;
                  if (file == null) return _iconContent();
                  return Image.file(
                    file,
                    fit: BoxFit.cover,
                    cacheWidth: (size * 3).round(),
                    errorBuilder: (_, _, _) => _iconContent(),
                  );
                },
              ),
      ),
    );
  }

  Widget _iconContent() =>
      Icon(icon, color: AppColors.primary, size: size * 0.42);
}

class PbMealRow extends StatelessWidget {
  const PbMealRow({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailingText,
    this.onTap,
    this.leadingIcon = Icons.restaurant_outlined,
    this.leadingPhoto,
    this.showChevron = false,
  });

  final String title;
  final String subtitle;
  final String? trailingText;
  final VoidCallback? onTap;
  final IconData leadingIcon;
  final Future<File?>? leadingPhoto;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            PbMealThumb(icon: leadingIcon, photo: leadingPhoto),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.cardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppText.small,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailingText != null) ...[
              const SizedBox(width: 10),
              Text(
                trailingText!,
                style: AppText.small.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.faint,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PbEmptyState extends StatelessWidget {
  const PbEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.restaurant_outlined,
    this.illustration,
    this.action,
    this.compact = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? illustration;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? 22 : 44,
        horizontal: 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          illustration ??
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary, size: 28),
              ),
          const SizedBox(height: 16),
          Text(title, style: AppText.sectionTitle, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: AppText.muted, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

class PbMessageCard extends StatelessWidget {
  const PbMessageCard({
    super.key,
    required this.message,
    this.isError = false,
    this.icon,
  });

  final String message;
  final bool isError;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final foreground = isError ? AppColors.danger : AppColors.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? AppColors.dangerSoft : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: foreground.withValues(alpha: 0.14)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ?? (isError ? Icons.error_outline : Icons.info_outline),
            size: 18,
            color: foreground,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppText.body.copyWith(
                color: isError ? AppColors.danger : AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PbGhostMark extends StatelessWidget {
  const PbGhostMark({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/peekabites_ghost.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}

enum PbBadgeTone { neutral, warning, danger }

class PbBadge extends StatelessWidget {
  const PbBadge({
    super.key,
    required this.label,
    this.tone = PbBadgeTone.neutral,
    this.icon,
    this.maxLines = 1,
  });

  final String label;
  final PbBadgeTone tone;
  final IconData? icon;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, defaultIcon) = switch (tone) {
      PbBadgeTone.neutral => (
        AppColors.primarySoft,
        AppColors.primary,
        Icons.check_circle_outline,
      ),
      PbBadgeTone.warning => (
        AppColors.warningSoft,
        AppColors.warning,
        Icons.info_outline,
      ),
      PbBadgeTone.danger => (
        AppColors.dangerSoft,
        AppColors.danger,
        Icons.warning_amber_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: foreground.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? defaultIcon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: AppText.small.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PbChoiceChip extends StatelessWidget {
  const PbChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.chipKey,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      key: chipKey,
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onSelected(),
      labelStyle: AppText.small.copyWith(
        color: selected ? Colors.white : AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surface,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
    );
  }
}

class PbFilterChip extends StatelessWidget {
  const PbFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.chipKey,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      key: chipKey,
      label: Text(label),
      selected: selected,
      showCheckmark: selected,
      checkmarkColor: AppColors.primary,
      onSelected: onSelected,
      labelStyle: AppText.small.copyWith(
        color: selected ? AppColors.primary : AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: AppColors.primarySoftStrong,
      backgroundColor: AppColors.surface,
      side: BorderSide(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.25)
            : AppColors.border,
      ),
    );
  }
}

Future<bool> showPbConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String cancelLabel = 'Keep it',
  String confirmLabel = 'Delete',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

String formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

String capitalizeFirst(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
