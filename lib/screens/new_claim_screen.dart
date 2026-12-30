import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../models/hospital_model.dart';
import '../models/klenz_models.dart';
import '../state/klenz_app_state.dart';
import '../widgets/klenz_widgets.dart' show KlenzDashedContainer;
import 'audit_results_screen.dart';
import 'billing_screen.dart';
import 'hospital_finder_screen.dart';

class _PendingUpload {
  final String filename;
  final Uint8List bytes;
  final String category;
  _PendingUpload({
    required this.filename,
    required this.bytes,
    required this.category,
  });
}

class NewClaimScreen extends StatefulWidget {
  final ClaimRecord? existingClaim;
  const NewClaimScreen({super.key, this.existingClaim});

  @override
  State<NewClaimScreen> createState() => _NewClaimScreenState();
}

class _NewClaimScreenState extends State<NewClaimScreen> {
  final _formKey = GlobalKey<FormState>();
  final _patientCtrl = TextEditingController();
  final _hospitalCtrl = TextEditingController();
  final _providerCtrl = TextEditingController();
  final _policyCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _admissionCtrl = TextEditingController();
  final _dischargeCtrl = TextEditingController();

  String _claimType = 'hospital';
  final List<_PendingUpload> _pendingFiles = [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final c = widget.existingClaim;
    if (c != null) {
      _patientCtrl.text = c.patientName;
      _hospitalCtrl.text = c.hospitalName;
      _providerCtrl.text = c.insuranceProvider;
      _policyCtrl.text = c.policyNumber;
      _amountCtrl.text = c.claimedAmount > 0 ? c.claimedAmount.round().toString() : '';
      _admissionCtrl.text = c.admissionDate;
      _dischargeCtrl.text = c.dischargeDate;
      _claimType = c.claimType;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final u = KlenzScope.of(context).currentUser;
        if (u != null) {
          _patientCtrl.text = u.fullName;
          _providerCtrl.text = u.insuranceProvider;
          _policyCtrl.text = u.policyHolderId;
        }
      });
    }
  }

  @override
  void dispose() {
    _patientCtrl.dispose();
    _hospitalCtrl.dispose();
    _providerCtrl.dispose();
    _policyCtrl.dispose();
    _amountCtrl.dispose();
    _admissionCtrl.dispose();
    _dischargeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDocuments() async {
    final category = await _selectCategorySheet();
    if (category == null) return;

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.any,
      );
      if (files.isEmpty) return;
      final loaded = <_PendingUpload>[];
      for (final f in files) {
        final bytes = await f.readAsBytes();
        loaded.add(
          _PendingUpload(
            filename: f.name,
            bytes: bytes,
            category: category,
          ),
        );
      }
      if (!mounted || loaded.isEmpty) return;
      setState(() => _pendingFiles.addAll(loaded));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('File picker error: $e')),
      );
    }
  }

  Future<String?> _selectCategorySheet() {
    const categories = [
      ('hospital_bill', 'Hospital Bill / Invoice'),
      ('discharge_summary', 'Discharge Summary'),
      ('insurance_policy', 'Insurance Policy PDF/Text'),
      ('prescription', 'Prescription'),
      ('lab_report', 'Laboratory Report'),
      ('diagnostic_report', 'Diagnostic / Radiology Report'),
      ('doctor_notes', 'Doctor Notes'),
      ('other', 'Other Supporting Document'),
    ];
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: KlenzColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Document category', style: KlenzTheme.heading(20)),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: categories
                      .map(
                        (c) => ListTile(
                          leading: const Icon(Icons.insert_drive_file_outlined, color: KlenzColors.blue),
                          title: Text(c.$2, style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                          onTap: () => Navigator.pop(ctx, c.$1),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit({required bool runAuditNow}) async {
    if (!_formKey.currentState!.validate()) return;
    if (runAuditNow &&
        widget.existingClaim == null &&
        !_pendingFiles.any((f) => f.category != 'insurance_policy')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: KlenzColors.ink,
          content: Text(
            'Upload at least one medical document (bill or discharge summary) before starting an audit, or tap "Save draft".',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final state = KlenzScope.of(context);
    try {
      final payload = {
        'patient_name': _patientCtrl.text.trim(),
        'hospital_name': _hospitalCtrl.text.trim(),
        'claim_type': _claimType,
        'insurance_provider': _providerCtrl.text.trim(),
        'policy_number': _policyCtrl.text.trim(),
        'admission_date': _admissionCtrl.text.trim(),
        'discharge_date': _dischargeCtrl.text.trim(),
        'claimed_amount': double.tryParse(_amountCtrl.text.replaceAll(',', '').trim()) ?? 0.0,
      };

      final saved = widget.existingClaim != null
          ? await state.updateClaim(widget.existingClaim!.id, payload)
          : await state.createClaim(payload);

      for (final file in _pendingFiles) {
        await state.uploadDocument(
          claimId: saved.id,
          filename: file.filename,
          bytes: file.bytes,
          category: file.category,
        );
      }

      if (!mounted) return;
      if (runAuditNow) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => AuditResultsScreen(claimId: saved.id, autoStartAudit: true),
          ),
        );
      } else {
        Navigator.pop(context, saved);
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      if (msg.toLowerCase().contains('free limit reached') || msg.toLowerCase().contains('upgrade to klenz pro')) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Free scan limit reached'),
            content: Text(msg),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: KlenzColors.blue, foregroundColor: Colors.white),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const BillingScreen()));
                },
                child: const Text('Upgrade (PKR 200/mo)'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: KlenzColors.highText, content: Text('Error: $msg')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingClaim != null;
    const types = [
      ('hospital', 'Hospital', Icons.local_hospital_outlined),
      ('opd', 'OPD', Icons.medical_services_outlined),
      ('dental', 'Dental', Icons.sentiment_satisfied_alt_outlined),
    ];

    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 12, KlenzSpacing.side, 8),
              child: Row(
                children: [
                  KlenzCircleIconButton(
                    icon: Icons.chevron_left_rounded,
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit claim' : 'New claim',
                      textAlign: TextAlign.center,
                      style: KlenzTheme.heading(20),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 10, KlenzSpacing.side, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KlenzDashedContainer(
                        radius: KlenzRadii.card,
                        fillColor: KlenzColors.white,
                        borderColor: KlenzColors.dashedBorder,
                        onTap: _pickDocuments,
                        child: SizedBox(
                          width: double.infinity,
                          height: 146,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: KlenzColors.lime,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(Icons.cloud_upload_outlined, color: KlenzColors.ink, size: 26),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _pendingFiles.isEmpty
                                      ? 'Upload documents'
                                      : '${_pendingFiles.length} file(s) attached',
                                  style: KlenzTheme.heading(16),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Bills, discharge summary, policy PDF/text',
                                  style: KlenzTheme.body(12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_pendingFiles.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _pendingFiles
                              .map(
                                (f) => Chip(
                                  backgroundColor: KlenzColors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                                  side: BorderSide.none,
                                  label: Text(f.filename, style: KlenzTheme.body(12, color: KlenzColors.ink, weight: FontWeight.w600)),
                                  onDeleted: () => setState(() => _pendingFiles.remove(f)),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 22),
                      Text('Claim type', style: KlenzTheme.heading(17)),
                      const SizedBox(height: 12),
                      Row(
                        children: types.map((t) {
                          final selected = _claimType == t.$1;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(right: t.$1 == 'dental' ? 0 : 10),
                              child: GestureDetector(
                                onTap: () => setState(() => _claimType = t.$1),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  decoration: BoxDecoration(
                                    color: selected ? KlenzColors.ink : KlenzColors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: selected ? null : KlenzTheme.cardShadow,
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(t.$3, size: 24, color: selected ? KlenzColors.lime : KlenzColors.ink),
                                      const SizedBox(height: 6),
                                      Text(
                                        t.$2,
                                        style: KlenzTheme.body(
                                          13,
                                          color: selected ? Colors.white : KlenzColors.ink,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),
                      Text('Details', style: KlenzTheme.heading(17)),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _patientCtrl,
                        decoration: const InputDecoration(hintText: 'Patient name'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _hospitalCtrl,
                        decoration: InputDecoration(
                          hintText: 'Hospital or clinic name',
                          suffixIcon: IconButton(
                            tooltip: 'Find nearby hospitals',
                            icon: const Icon(Icons.map_outlined, color: KlenzColors.blue),
                            onPressed: () async {
                              final picked = await Navigator.push<HospitalModel>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => HospitalFinderScreen(
                                    selectionMode: true,
                                    initialInsurer: _providerCtrl.text.trim(),
                                  ),
                                ),
                              );
                              if (picked != null && mounted) {
                                setState(() {
                                  _hospitalCtrl.text = picked.name;
                                });
                              }
                            },
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Claimed amount (Rs)'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _providerCtrl,
                        decoration: const InputDecoration(hintText: 'Insurance provider (e.g., Jubilee Life Insurance)'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _policyCtrl,
                        decoration: const InputDecoration(hintText: 'Policy number'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _admissionCtrl,
                              decoration: const InputDecoration(hintText: 'Admit (YYYY-MM-DD)'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _dischargeCtrl,
                              decoration: const InputDecoration(hintText: 'Discharge (YYYY-MM-DD)'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 8, KlenzSpacing.side, 18),
              child: Column(
                children: [
                  KlenzButton(
                    label: isEditing ? 'Save and re-run audit' : 'Start audit',
                    variant: KlenzButtonVariant.blue,
                    trailingIcon: Icons.arrow_forward_rounded,
                    height: 56,
                    isLoading: _submitting,
                    onPressed: () => _submit(runAuditNow: true),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _submitting ? null : () => _submit(runAuditNow: false),
                    child: Text(
                      isEditing ? 'Save changes only' : 'Save draft',
                      style: KlenzTheme.body(13.5, color: KlenzColors.muted, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
