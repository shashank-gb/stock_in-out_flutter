class AiChatResponse {
  final String message;
  final String chartType; // BAR, LINE, PIE, KPI, or NONE
  final String? chartTitle;
  final String? xAxisKey;
  final List<String> yAxisKeys;
  final List<Map<String, dynamic>> data;
  final String? executedSql;

  const AiChatResponse({
    required this.message,
    this.chartType = 'NONE',
    this.chartTitle,
    this.xAxisKey,
    this.yAxisKeys = const [],
    this.data = const [],
    this.executedSql,
  });

  Map<String, dynamic> toJson() => {
        'message': message,
        'chartType': chartType,
        'chartTitle': chartTitle,
        'xAxisKey': xAxisKey,
        'yAxisKeys': yAxisKeys,
        'data': data,
        'executedSql': executedSql,
      };

  factory AiChatResponse.fromJson(Map<String, dynamic> json) {
    // Unwrap nested data object if present
    final Map<String, dynamic> map = (json.containsKey('data') && json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;

    final msgText = map['message']?.toString() ??
        map['response']?.toString() ??
        map['answer']?.toString() ??
        map['text']?.toString() ??
        '';

    final cType = (map['chartType'] ?? map['chart_type'])?.toString().toUpperCase() ?? 'NONE';
    final cTitle = (map['chartTitle'] ?? map['chart_title'])?.toString();
    final xKey = (map['xAxisKey'] ?? map['x_axis_key'])?.toString();

    final List<String> yKeys = [];
    final rawYKeys = map['yAxisKeys'] ?? map['y_axis_keys'];
    if (rawYKeys is List) {
      for (final k in rawYKeys) {
        if (k != null && k.toString().trim().isNotEmpty) {
          yKeys.add(k.toString().trim());
        }
      }
    }

    final List<Map<String, dynamic>> rows = [];
    final rawData = map['data'];
    if (rawData is List) {
      for (final item in rawData) {
        if (item is Map) {
          rows.add(Map<String, dynamic>.from(item));
        }
      }
    }

    final sqlText = (map['executedSql'] ?? map['executed_sql'] ?? map['sql'])?.toString();

    return AiChatResponse(
      message: msgText,
      chartType: cType,
      chartTitle: cTitle,
      xAxisKey: xKey,
      yAxisKeys: yKeys,
      data: rows,
      executedSql: sqlText,
    );
  }
}
