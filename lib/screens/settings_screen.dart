import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_receipt_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _shopNameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _upiCtrl;
  late TextEditingController _termsCtrl;
  late TextEditingController _chip1Ctrl;
  late TextEditingController _chip2Ctrl;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _titleCtrl = TextEditingController(text: settings.documentTitle);
    _shopNameCtrl = TextEditingController(text: settings.shopName);
    _phoneCtrl = TextEditingController(text: settings.shopPhone);
    _addressCtrl = TextEditingController(text: settings.shopAddress);
    _upiCtrl = TextEditingController(text: settings.upiOrPaymentNote);
    _termsCtrl = TextEditingController(text: settings.footerTerms);

    _chip1Ctrl = TextEditingController(
      text: settings.customPill1 != null
          ? (settings.customPill1! % 1 == 0 ? settings.customPill1!.toInt().toString() : settings.customPill1!.toString())
          : '',
    );
    _chip2Ctrl = TextEditingController(
      text: settings.customPill2 != null
          ? (settings.customPill2! % 1 == 0 ? settings.customPill2!.toInt().toString() : settings.customPill2!.toString())
          : '',
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _shopNameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _upiCtrl.dispose();
    _termsCtrl.dispose();
    _chip1Ctrl.dispose();
    _chip2Ctrl.dispose();
    super.dispose();
  }

  void _saveSettings() {
    final notifier = ref.read(settingsProvider.notifier);

    notifier.updatePdfTemplate(
      documentTitle: _titleCtrl.text.trim().isEmpty ? 'ESTIMATE' : _titleCtrl.text.trim(),
      shopName: _shopNameCtrl.text.trim().isEmpty ? 'Metal Utensils Store' : _shopNameCtrl.text.trim(),
      shopPhone: _phoneCtrl.text.trim(),
      shopAddress: _addressCtrl.text.trim(),
      upiOrPaymentNote: _upiCtrl.text.trim(),
      footerTerms: _termsCtrl.text.trim().isEmpty
          ? '* This is an estimate/quotation only, not a tax invoice. Prices subject to change.'
          : _termsCtrl.text.trim(),
    );

    final c1 = double.tryParse(_chip1Ctrl.text.trim());
    final c2 = double.tryParse(_chip2Ctrl.text.trim());
    notifier.updateCustomPill1(c1 != null && c1 > 0 ? c1 : null);
    notifier.updateCustomPill2(c2 != null && c2 > 0 ? c2 : null);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Settings & PDF template saved successfully'),
        backgroundColor: Color(0xFF0F766E),
      ),
    );
  }

  Future<void> _previewSamplePdf() async {
    final settings = ref.read(settingsProvider);
    final sampleEvent = TransactionEvent(
      id: 'sample_evt',
      billNumber: '20261128-1',
      type: LedgerType.sale,
      partyName: 'Sri Venkateshwara Stores',
      date: DateTime.now(),
      totalAmount: 3350.0,
      note: 'UPI Payment Received',
      items: const [
        TransactionEventItem(
          productId: 'p1',
          productName: 'Gejje Kadhai (Brass)',
          quantity: 2.500,
          unit: UnitType.kg,
          unitPrice: 740.0,
          lineTotal: 1850.0,
        ),
        TransactionEventItem(
          productId: 'p2',
          productName: 'Triply Deep Kadhai (24cm)',
          quantity: 2.0,
          unit: UnitType.pcs,
          unitPrice: 750.0,
          lineTotal: 1500.0,
        ),
      ],
    );

    try {
      await PdfReceiptService.shareSaleEstimate(sampleEvent, settings);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating PDF preview: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('App Settings & Estimates', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.check, color: Color(0xFF0F766E)),
            tooltip: 'Save Settings',
            onPressed: _saveSettings,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section 1: Events & History Display Range
            const Text('1. Transaction History Range', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Default filter range for Events feed:',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<EventHistoryFilter>(
                    value: settings.eventHistoryFilter,
                    decoration: const InputDecoration(
                      labelText: 'History Filter Range',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: EventHistoryFilter.values
                        .map((f) => DropdownMenuItem(value: f, child: Text(f.label)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        ref.read(settingsProvider.notifier).updateEventHistoryFilter(val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: settings.aiLanguage,
                    decoration: const InputDecoration(
                      labelText: 'AI Assistant Language',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'kn', child: Text('ಕನ್ನಡ (Kannada)')),
                      DropdownMenuItem(value: 'hi', child: Text('हिन्दी (Hindi)')),
                      DropdownMenuItem(value: 'ta', child: Text('தமிழ் (Tamil)')),
                      DropdownMenuItem(value: 'te', child: Text('తెలుగు (Telugu)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        ref.read(settingsProvider.notifier).updateAiLanguage(val);
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Section 2: Global Quick-Quantity Shortcuts
            const Text('2. Global Quick-Quantity Shortcuts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _chip1Ctrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Quick Chip 1 Slot',
                            hintText: 'e.g. 12',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _chip2Ctrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Quick Chip 2 Slot',
                            hintText: 'e.g. 25',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Section 3: PDF Estimate Template Details
            const Text('3. Customer PDF Estimate Template', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: ['ESTIMATE', 'QUOTATION', 'ROUGH BILL', 'PROFORMA ESTIMATE'].contains(_titleCtrl.text)
                        ? _titleCtrl.text
                        : 'ESTIMATE',
                    decoration: const InputDecoration(
                      labelText: 'Document Title Label *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ESTIMATE', child: Text('ESTIMATE')),
                      DropdownMenuItem(value: 'QUOTATION', child: Text('QUOTATION')),
                      DropdownMenuItem(value: 'ROUGH BILL', child: Text('ROUGH BILL')),
                      DropdownMenuItem(value: 'PROFORMA ESTIMATE', child: Text('PROFORMA ESTIMATE')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _titleCtrl.text = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _shopNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Shop / Business Name',
                      hintText: 'e.g. Sri Venkateshwara Metal Mart',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone / WhatsApp Number',
                      hintText: 'e.g. +91 98765 43210',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Shop Address / Location',
                      hintText: 'e.g. Main Market Road, Davanagere',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _upiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Payment / UPI Note (Optional)',
                      hintText: 'e.g. UPI ID: shop@okicici',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _termsCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Footer Disclaimer / Terms',
                      hintText: 'e.g. Estimate only • Not a GST tax invoice',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _previewSamplePdf,
                      icon: const Icon(Icons.picture_as_pdf, color: Color(0xFF0F766E)),
                      label: const Text('Preview & Share Sample PDF Estimate'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Save Settings Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _saveSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.check_circle_outline, size: 20),
                label: const Text('Save Settings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
