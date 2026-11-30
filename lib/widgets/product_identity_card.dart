import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';

class ProductIdentityCard extends StatelessWidget {
  final Product product;
  final bool isPurchase;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showPrice;
  final bool showStock;

  const ProductIdentityCard({
    super.key,
    required this.product,
    this.isPurchase = false,
    this.trailing,
    this.onTap,
    this.showPrice = true,
    this.showStock = true,
  });

  String _getMonogram(String material) {
    final clean = material.trim().toUpperCase();
    if (clean.contains('STEEL')) return 'SS';
    if (clean.contains('BRASS')) return 'BR';
    if (clean.contains('COPPER')) return 'CU';
    if (clean.contains('ALUM')) return 'AL';
    if (clean.contains('CAST') || clean.contains('IRON')) return 'CI';
    return clean.isNotEmpty ? (clean.length >= 2 ? clean.substring(0, 2) : clean) : 'UT';
  }

  Color _getMonogramBg(String material) {
    final clean = material.trim().toUpperCase();
    if (clean.contains('STEEL')) return AppColors.purchaseBlueSoft;
    if (clean.contains('BRASS')) return AppColors.warningAmberSoft;
    if (clean.contains('COPPER')) return const Color(0xFFFFEDD5);
    if (clean.contains('ALUM')) return AppColors.border;
    if (clean.contains('CAST') || clean.contains('IRON')) return AppColors.surfaceMuted;
    return AppColors.saleEmeraldSoft;
  }

  Color _getMonogramFg(String material) {
    final clean = material.trim().toUpperCase();
    if (clean.contains('STEEL')) return AppColors.purchaseBlue;
    if (clean.contains('BRASS')) return AppColors.warningAmber;
    if (clean.contains('COPPER')) return const Color(0xFFC2410C);
    if (clean.contains('ALUM')) return AppColors.inkSecondary;
    if (clean.contains('CAST') || clean.contains('IRON')) return AppColors.inkPrimary;
    return AppColors.brandTeal;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);
    final isLow = product.isLowStock;
    final isZero = product.currentStock <= 0;
    final price = isPurchase ? product.costPrice : product.sellingPrice;

    final double maxRef = (product.minStockAlert * 2 > 0) ? product.minStockAlert * 2 : 10.0;
    final double stockRatio = (product.currentStock / maxRef).clamp(0.0, 1.0);
    final Color progressColor = isZero
        ? AppColors.dangerRose
        : (isLow ? AppColors.warningAmber : AppColors.saleEmerald);

    return Container(
      margin: const EdgeInsets.only(bottom: AppDimens.itemGap),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        border: Border.all(
          color: isZero
              ? AppColors.dangerRoseBorder
              : (isLow ? AppColors.warningAmberBorder : AppColors.border),
          width: isLow || isZero ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 46×46px Monogram Material Avatar Tile
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _getMonogramBg(product.material),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getMonogram(product.material),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _getMonogramFg(product.material),
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Center Product Identity Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Name + Size Pill
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          product.name,
                          style: AppTextStyles.cardTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            product.size,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ),
                        if (product.modelName != null && product.modelName!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              product.modelName!,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Row 2: Brand • Material • SKU
                    Text(
                      '${product.brand}  •  ${product.material}  •  ${product.sku}',
                      style: AppTextStyles.cardSubtitle.copyWith(fontFamily: 'monospace', fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Row 3: Stock Health Indicator & Prices
                    Row(
                      children: [
                        if (showStock) ...[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isZero ? 'OUT OF STOCK' : (isLow ? 'LOW STOCK' : 'HEALTHY'),
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: progressColor,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Text(
                                      product.formattedStock,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: progressColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: stockRatio,
                                    minHeight: 4,
                                    backgroundColor: AppColors.border,
                                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        if (showPrice)
                          Text(
                            '${isPurchase ? "Buy" : "Sell"}: ${currencyFormatter.format(price)}',
                            style: AppTextStyles.tabularValue.copyWith(fontSize: 12, color: AppColors.brandTeal),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
