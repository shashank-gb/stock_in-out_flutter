import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/ai_chat_response.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';

class AiAnalyticsChartCard extends StatelessWidget {
  final AiChatResponse analytics;

  const AiAnalyticsChartCard({
    super.key,
    required this.analytics,
  });

  dynamic _getValueCaseInsensitive(Map<String, dynamic> row, String key) {
    if (row.containsKey(key)) return row[key];
    final lowerKey = key.toLowerCase();
    for (final entry in row.entries) {
      if (entry.key.toLowerCase() == lowerKey) return entry.value;
    }
    return null;
  }

  double _parseNumericValue(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val.trim()) ?? 0.0;
    return 0.0;
  }

  String _formatNumber(double val) {
    if (val >= 1000) {
      final formatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);
      return formatter.format(val);
    }
    return val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(1);
  }

  String _prettifyHeader(String key) {
    final words = key.replaceAll('_', ' ').replaceAll('-', ' ').trim().split(RegExp(r'\s+'));
    return words
        .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
        .join(' ');
  }

  String _formatCellValue(String key, dynamic rawVal) {
    if (rawVal == null) return '-';

    final lowerKey = key.toLowerCase();

    if (rawVal is String) {
      final str = rawVal.trim();
      if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(str)) {
        final parsed = DateTime.tryParse(str);
        if (parsed != null) {
          return DateFormat('dd MMM, hh:mm a').format(parsed.toLocal());
        }
      }
      if (str.isEmpty) return '-';
      return str;
    }

    if (rawVal is num) {
      final double val = rawVal.toDouble();
      if (lowerKey.contains('price') ||
          lowerKey.contains('amount') ||
          lowerKey.contains('subtotal') ||
          lowerKey.contains('total') ||
          lowerKey.contains('cost') ||
          lowerKey.contains('rate') ||
          lowerKey.contains('valuation')) {
        final formatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 2);
        return formatter.format(val);
      }
      if (lowerKey.contains('quantity') || lowerKey.contains('qty') || lowerKey.contains('stock')) {
        return formatQty(val);
      }
      return val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(2);
    }

    return rawVal.toString();
  }

  @override
  Widget build(BuildContext context) {
    final chartType = analytics.chartType.toUpperCase().trim();
    if (analytics.data.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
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
        children: [
          if (analytics.chartTitle != null && analytics.chartTitle!.trim().isNotEmpty) ...[
            Text(
              analytics.chartTitle!.trim(),
              style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 12),
          ],
          _buildChartContent(context, chartType),
        ],
      ),
    );
  }

  Widget _buildChartContent(BuildContext context, String chartType) {
    switch (chartType) {
      case 'BAR':
        return _buildBarChart();
      case 'LINE':
        return _buildLineChart();
      case 'PIE':
        return _buildPieChart();
      case 'KPI':
        return _buildKpiCard();
      default:
        return _buildDataTable();
    }
  }

  Widget _buildBarChart() {
    final xKey = analytics.xAxisKey ?? 'label';
    final yKeys = analytics.yAxisKeys.isNotEmpty ? analytics.yAxisKeys : ['value'];

    double minVal = 0.0;
    double maxVal = 0.0;
    for (final row in analytics.data) {
      for (final yk in yKeys) {
        final val = _parseNumericValue(_getValueCaseInsensitive(row, yk));
        if (val > maxVal) maxVal = val;
        if (val < minVal) minVal = val;
      }
    }

    final double minY = minVal < 0 ? minVal * 1.2 : 0.0;
    final double maxY = maxVal > 0 ? maxVal * 1.2 : (minVal < 0 ? 0.0 : 10.0);

    final barGroups = List.generate(analytics.data.length, (idx) {
      final row = analytics.data[idx];
      final rodDataList = <BarChartRodData>[];

      for (int yIdx = 0; yIdx < yKeys.length; yIdx++) {
        final yk = yKeys[yIdx];
        final val = _parseNumericValue(_getValueCaseInsensitive(row, yk));
        final defaultColor = yIdx == 0
            ? AppColors.brandTeal
            : (yIdx == 1 ? AppColors.purchaseBlue : AppColors.saleEmerald);
        final color = val < 0 ? Colors.red.shade600 : defaultColor;

        rodDataList.add(
          BarChartRodData(
            fromY: 0,
            toY: val,
            color: color,
            width: yKeys.length > 1 ? 12 : 18,
            borderRadius: val < 0
                ? const BorderRadius.vertical(bottom: Radius.circular(4))
                : const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        );
      }

      return BarChartGroupData(
        x: idx,
        barRods: rodDataList,
      );
    });

    return SizedBox(
      height: 180,
      child: BarChart(
        BarChartData(
          minY: minY,
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          barGroups: barGroups,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => const FlLine(color: AppColors.border, strokeWidth: 0.5),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            extraLinesOnTop: true,
            horizontalLines: [
              HorizontalLine(
                y: 0,
                color: const Color(0xFF94A3B8),
                strokeWidth: 1.5,
              ),
            ],
          ),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, meta) {
                  if (val == 0) return const SizedBox.shrink();
                  final absVal = val.abs();
                  final prefix = val < 0 ? '-' : '';
                  final formattedText = absVal >= 1000
                      ? '$prefix${(absVal / 1000).toStringAsFixed(0)}k'
                      : '$prefix${val.toInt()}';
                  return Text(
                    formattedText,
                    style: const TextStyle(fontSize: 9, color: AppColors.inkMuted),
                  );
                },
              ),
            ),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx >= 0 && idx < analytics.data.length) {
                    final label = _getValueCaseInsensitive(analytics.data[idx], xKey)?.toString() ?? '';
                    final shortLabel = label.length > 8 ? '${label.substring(0, 6)}..' : label;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        shortLabel,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.inkSecondary),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final row = analytics.data[groupIndex];
                final xLabel = _getValueCaseInsensitive(row, xKey)?.toString() ?? '';
                final yKeyName = yKeys.length > rodIndex ? yKeys[rodIndex] : '';
                return BarTooltipItem(
                  '$xLabel\n$yKeyName: ${_formatNumber(rod.toY)}',
                  const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLineChart() {
    final xKey = analytics.xAxisKey ?? 'label';
    final yKey = analytics.yAxisKeys.isNotEmpty ? analytics.yAxisKeys.first : 'value';

    final spots = <FlSpot>[];
    double minVal = 0.0;
    double maxVal = 0.0;

    for (int i = 0; i < analytics.data.length; i++) {
      final val = _parseNumericValue(_getValueCaseInsensitive(analytics.data[i], yKey));
      if (val > maxVal) maxVal = val;
      if (val < minVal) minVal = val;
      spots.add(FlSpot(i.toDouble(), val));
    }

    final double minY = minVal < 0 ? minVal * 1.2 : 0.0;
    final double maxY = maxVal > 0 ? maxVal * 1.2 : (minVal < 0 ? 0.0 : 10.0);

    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => const FlLine(color: AppColors.border, strokeWidth: 0.5),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            extraLinesOnTop: true,
            horizontalLines: [
              HorizontalLine(
                y: 0,
                color: const Color(0xFF94A3B8),
                strokeWidth: 1.5,
              ),
            ],
          ),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, meta) {
                  if (val == 0) return const SizedBox.shrink();
                  final absVal = val.abs();
                  final prefix = val < 0 ? '-' : '';
                  final formattedText = absVal >= 1000
                      ? '$prefix${(absVal / 1000).toStringAsFixed(0)}k'
                      : '$prefix${val.toInt()}';
                  return Text(
                    formattedText,
                    style: const TextStyle(fontSize: 9, color: AppColors.inkMuted),
                  );
                },
              ),
            ),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx >= 0 && idx < analytics.data.length) {
                    final label = _getValueCaseInsensitive(analytics.data[idx], xKey)?.toString() ?? '';
                    final shortLabel = label.length > 8 ? '${label.substring(0, 6)}..' : label;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        shortLabel,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.inkSecondary),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppColors.purchaseBlue,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: AppColors.purchaseBlueSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPieChart() {
    final xKey = analytics.xAxisKey ?? 'label';
    final yKey = analytics.yAxisKeys.isNotEmpty ? analytics.yAxisKeys.first : 'value';

    final palette = const [
      AppColors.brandTeal,
      AppColors.purchaseBlue,
      AppColors.saleEmerald,
      AppColors.warningAmber,
      Color(0xFF8B5CF6),
      Color(0xFFEC4899),
    ];

    double totalSum = 0.0;
    final List<Map<String, dynamic>> parsedItems = [];

    for (int i = 0; i < analytics.data.length; i++) {
      final row = analytics.data[i];
      final label = _getValueCaseInsensitive(row, xKey)?.toString() ?? 'Item $i';
      final val = _parseNumericValue(_getValueCaseInsensitive(row, yKey));
      totalSum += val;
      parsedItems.add({'label': label, 'value': val, 'color': palette[i % palette.length]});
    }

    final sections = parsedItems.map((item) {
      final val = item['value'] as double;
      final pct = totalSum > 0 ? (val / totalSum * 100) : 0.0;
      return PieChartSectionData(
        value: val,
        color: item['color'] as Color,
        radius: 36,
        showTitle: true,
        title: '${pct.toStringAsFixed(0)}%',
        titleStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
      );
    }).toList();

    return Column(
      children: [
        SizedBox(
          height: 150,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 36,
              sections: sections,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Legend below
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: parsedItems.map((item) {
            final color = item['color'] as Color;
            final label = item['label'] as String;
            final val = item['value'] as double;

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 4),
                Text(
                  '$label: ${_formatNumber(val)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.inkSecondary, fontWeight: FontWeight.w600),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildKpiCard() {
    final firstRow = analytics.data.first;
    final keys = analytics.yAxisKeys.isNotEmpty ? analytics.yAxisKeys : firstRow.keys.toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.purchaseBlueSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.purchaseBlueBorder),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 12,
        children: keys.map((k) {
          final rawVal = _getValueCaseInsensitive(firstRow, k);
          final formatted = _formatCellValue(k, rawVal);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _prettifyHeader(k),
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.purchaseBlue, letterSpacing: 0.5),
              ),
              const SizedBox(height: 2),
              Text(
                formatted,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.purchaseBlue),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDataTable() {
    if (analytics.data.isEmpty) return const SizedBox.shrink();

    final firstRow = analytics.data.first;
    final keys = firstRow.keys.toList();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
            headingRowHeight: 38,
            dataRowMinHeight: 38,
            dataRowMaxHeight: 42,
            horizontalMargin: 12,
            columnSpacing: 16,
            columns: keys.map((k) {
              return DataColumn(
                label: Text(
                  _prettifyHeader(k),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF334155),
                  ),
                ),
              );
            }).toList(),
            rows: analytics.data.map((row) {
              return DataRow(
                cells: keys.map((k) {
                  final rawVal = _getValueCaseInsensitive(row, k);
                  final formatted = _formatCellValue(k, rawVal);
                  final isNumericOrMoney = rawVal is num ||
                      k.toLowerCase().contains('price') ||
                      k.toLowerCase().contains('amount') ||
                      k.toLowerCase().contains('subtotal');

                  return DataCell(
                    Text(
                      formatted,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isNumericOrMoney ? FontWeight.bold : FontWeight.normal,
                        color: const Color(0xFF0F172A),
                        fontFamily: isNumericOrMoney ? 'monospace' : null,
                      ),
                    ),
                  );
                }).toList(),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
