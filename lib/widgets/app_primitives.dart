import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum StatusVariant {
  sale,
  purchase,
  warning,
  danger,
  neutral,
}

class AppStatusBadge extends StatelessWidget {
  final String label;
  final StatusVariant variant;
  final IconData? icon;

  const AppStatusBadge({
    super.key,
    required this.label,
    required this.variant,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    Color border;

    switch (variant) {
      case StatusVariant.sale:
        bg = AppColors.saleEmeraldSoft;
        fg = AppColors.saleEmerald;
        border = AppColors.saleEmeraldBorder;
        break;
      case StatusVariant.purchase:
        bg = AppColors.purchaseBlueSoft;
        fg = AppColors.purchaseBlue;
        border = AppColors.purchaseBlueBorder;
        break;
      case StatusVariant.warning:
        bg = AppColors.warningAmberSoft;
        fg = AppColors.warningAmber;
        border = AppColors.warningAmberBorder;
        break;
      case StatusVariant.danger:
        bg = AppColors.dangerRoseSoft;
        fg = AppColors.dangerRose;
        border = AppColors.dangerRoseBorder;
        break;
      case StatusVariant.neutral:
        bg = AppColors.surfaceMuted;
        fg = AppColors.inkSecondary;
        border = AppColors.border;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppDimens.pillRadius),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.badgeLabel.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

class AppSectionCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final IconData? icon;
  final Color? iconColor;
  final Color? iconBg;
  final EdgeInsetsGeometry padding;

  const AppSectionCard({
    super.key,
    required this.child,
    this.title,
    this.icon,
    this.iconColor,
    this.iconBg,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: iconBg ?? AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 16, color: iconColor ?? AppColors.brandTeal),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  title!.toUpperCase(),
                  style: AppTextStyles.sectionHeader,
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

class AppPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? backgroundColor;
  final IconData? icon;

  const AppPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.backgroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.brandTeal;

    return SizedBox(
      width: double.infinity,
      height: AppDimens.buttonHeight,
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          ),
        ),
        icon: isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : (icon != null ? Icon(icon, size: 20) : const SizedBox.shrink()),
        label: Text(
          isLoading ? 'Processing...' : label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
