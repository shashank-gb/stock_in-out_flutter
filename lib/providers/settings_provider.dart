import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum EventHistoryFilter {
  last7Days,
  last30Days,
  last90Days,
  allTime;

  String get label {
    switch (this) {
      case EventHistoryFilter.last7Days:
        return 'Last 7 Days';
      case EventHistoryFilter.last30Days:
        return 'Last 30 Days';
      case EventHistoryFilter.last90Days:
        return 'Last 90 Days';
      case EventHistoryFilter.allTime:
        return 'All Time';
    }
  }

  bool matches(DateTime date) {
    final now = DateTime.now();
    switch (this) {
      case EventHistoryFilter.last7Days:
        return date.isAfter(now.subtract(const Duration(days: 7)));
      case EventHistoryFilter.last30Days:
        return date.isAfter(now.subtract(const Duration(days: 30)));
      case EventHistoryFilter.last90Days:
        return date.isAfter(now.subtract(const Duration(days: 90)));
      case EventHistoryFilter.allTime:
        return true;
    }
  }

  static EventHistoryFilter fromString(String? value) {
    if (value == null) return EventHistoryFilter.last30Days;
    return EventHistoryFilter.values.firstWhere(
      (e) => e.name == value,
      orElse: () => EventHistoryFilter.last30Days,
    );
  }
}

class SettingsState {
  final EventHistoryFilter eventHistoryFilter;
  final double? customPill1;
  final double? customPill2;
  final String documentTitle;
  final String shopName;
  final String shopPhone;
  final String shopAddress;
  final String upiOrPaymentNote;
  final String footerTerms;
  final String aiLanguage;

  const SettingsState({
    this.eventHistoryFilter = EventHistoryFilter.last30Days,
    this.customPill1,
    this.customPill2,
    this.documentTitle = 'ESTIMATE',
    this.shopName = 'Metal Utensils Store',
    this.shopPhone = '',
    this.shopAddress = '',
    this.upiOrPaymentNote = '',
    this.footerTerms = '* This is an estimate/quotation only, not a tax invoice. Prices subject to change.',
    this.aiLanguage = 'en',
  });

  SettingsState copyWith({
    EventHistoryFilter? eventHistoryFilter,
    double? customPill1,
    double? customPill2,
    String? documentTitle,
    String? shopName,
    String? shopPhone,
    String? shopAddress,
    String? upiOrPaymentNote,
    String? footerTerms,
    String? aiLanguage,
  }) {
    return SettingsState(
      eventHistoryFilter: eventHistoryFilter ?? this.eventHistoryFilter,
      customPill1: customPill1 ?? this.customPill1,
      customPill2: customPill2 ?? this.customPill2,
      documentTitle: documentTitle ?? this.documentTitle,
      shopName: shopName ?? this.shopName,
      shopPhone: shopPhone ?? this.shopPhone,
      shopAddress: shopAddress ?? this.shopAddress,
      upiOrPaymentNote: upiOrPaymentNote ?? this.upiOrPaymentNote,
      footerTerms: footerTerms ?? this.footerTerms,
      aiLanguage: aiLanguage ?? this.aiLanguage,
    );
  }

  Map<String, dynamic> toJson() => {
        'eventHistoryFilter': eventHistoryFilter.name,
        'customPill1': customPill1,
        'customPill2': customPill2,
        'documentTitle': documentTitle,
        'shopName': shopName,
        'shopPhone': shopPhone,
        'shopAddress': shopAddress,
        'upiOrPaymentNote': upiOrPaymentNote,
        'footerTerms': footerTerms,
        'aiLanguage': aiLanguage,
      };

  factory SettingsState.fromJson(Map<String, dynamic> json) {
    return SettingsState(
      eventHistoryFilter: EventHistoryFilter.fromString(json['eventHistoryFilter'] as String?),
      customPill1: (json['customPill1'] as num?)?.toDouble(),
      customPill2: (json['customPill2'] as num?)?.toDouble(),
      documentTitle: json['documentTitle'] as String? ?? 'ESTIMATE',
      shopName: json['shopName'] as String? ?? 'Metal Utensils Store',
      shopPhone: json['shopPhone'] as String? ?? '',
      shopAddress: json['shopAddress'] as String? ?? '',
      upiOrPaymentNote: json['upiOrPaymentNote'] as String? ?? '',
      footerTerms: json['footerTerms'] as String? ?? '* This is an estimate/quotation only, not a tax invoice. Prices subject to change.',
      aiLanguage: json['aiLanguage'] as String? ?? 'en',
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(const SettingsState()) {
    _load();
  }

  static const String _key = 'app_settings_json';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        state = SettingsState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } else {
        // Fallback to individual custom pills if previously saved
        final p1 = prefs.getDouble('custom_adjust_pill_1');
        final p2 = prefs.getDouble('custom_adjust_pill_2');
        if (p1 != null || p2 != null) {
          state = state.copyWith(customPill1: p1, customPill2: p2);
        }
      }
    } catch (_) {}
  }

  Future<void> _persist(SettingsState newState) async {
    state = newState;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(newState.toJson()));
      if (newState.customPill1 != null) {
        await prefs.setDouble('custom_adjust_pill_1', newState.customPill1!);
      }
      if (newState.customPill2 != null) {
        await prefs.setDouble('custom_adjust_pill_2', newState.customPill2!);
      }
    } catch (_) {}
  }

  void updateEventHistoryFilter(EventHistoryFilter filter) {
    _persist(state.copyWith(eventHistoryFilter: filter));
  }

  void updateCustomPill1(double? val) {
    _persist(state.copyWith(customPill1: val));
  }

  void updateCustomPill2(double? val) {
    _persist(state.copyWith(customPill2: val));
  }

  void updateAiLanguage(String lang) {
    _persist(state.copyWith(aiLanguage: lang));
  }

  void updatePdfTemplate({
    String? documentTitle,
    String? shopName,
    String? shopPhone,
    String? shopAddress,
    String? upiOrPaymentNote,
    String? footerTerms,
  }) {
    _persist(state.copyWith(
      documentTitle: documentTitle,
      shopName: shopName,
      shopPhone: shopPhone,
      shopAddress: shopAddress,
      upiOrPaymentNote: upiOrPaymentNote,
      footerTerms: footerTerms,
    ));
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier();
});
