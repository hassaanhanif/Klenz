class KlenzUser {
  final String id;
  final String fullName;
  final String email;
  final String policyHolderId;
  final String insuranceProvider;
  final String phone;
  final bool autoAuditEnabled;
  final bool instantAlertsEnabled;
  final bool strictComplianceMode;
  final bool biometricLockEnabled;
  final bool isAdmin;
  final String plan;
  final int scansUsed;

  const KlenzUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.policyHolderId,
    required this.insuranceProvider,
    required this.phone,
    required this.autoAuditEnabled,
    required this.instantAlertsEnabled,
    required this.strictComplianceMode,
    required this.biometricLockEnabled,
    this.isAdmin = false,
    this.plan = 'free',
    this.scansUsed = 0,
  });

  String get firstName => fullName.trim().split(' ').first;

  factory KlenzUser.fromJson(Map<String, dynamic> j) => KlenzUser(
        id: j['id'] ?? '',
        fullName: j['full_name'] ?? '',
        email: j['email'] ?? '',
        policyHolderId: j['policy_holder_id'] ?? '',
        insuranceProvider: j['insurance_provider'] ?? 'Premier Health Shield',
        phone: j['phone'] ?? '',
        autoAuditEnabled: j['auto_audit_enabled'] ?? true,
        instantAlertsEnabled: j['instant_alerts_enabled'] ?? true,
        strictComplianceMode: j['strict_compliance_mode'] ?? false,
        biometricLockEnabled: j['biometric_lock_enabled'] ?? true,
        isAdmin: j['is_admin'] ?? false,
        plan: j['plan']?.toString() ?? 'free',
        scansUsed: (j['scans_used'] as num?)?.toInt() ?? 0,
      );
}

class ClaimRecord {
  final String id;
  final String patientName;
  final String hospitalName;
  final String claimType; // hospital | opd | dental
  final String insuranceProvider;
  final String? policyProductId;
  final String policyProductName;
  final String policyNumber;
  final String admissionDate;
  final String dischargeDate;
  final double claimedAmount;
  final double approvedAmount;
  final String status;
  final int readinessScore;
  final int issuesCount;
  final String notes;
  final int documentCount;
  final String? latestAuditId;
  final String updatedAt;

  const ClaimRecord({
    required this.id,
    required this.patientName,
    required this.hospitalName,
    required this.claimType,
    required this.insuranceProvider,
    this.policyProductId,
    this.policyProductName = '',
    required this.policyNumber,
    required this.admissionDate,
    required this.dischargeDate,
    required this.claimedAmount,
    required this.approvedAmount,
    required this.status,
    required this.readinessScore,
    required this.issuesCount,
    required this.notes,
    required this.documentCount,
    this.latestAuditId,
    required this.updatedAt,
  });

  factory ClaimRecord.fromJson(Map<String, dynamic> j) => ClaimRecord(
        id: j['id'] ?? '',
        patientName: j['patient_name'] ?? '',
        hospitalName: j['hospital_name'] ?? '',
        claimType: j['claim_type'] ?? 'hospital',
        insuranceProvider: j['insurance_provider'] ?? '',
        policyProductId: j['policy_product_id'],
        policyProductName: j['policy_product_name'] ?? '',
        policyNumber: j['policy_number'] ?? '',
        admissionDate: j['admission_date'] ?? '',
        dischargeDate: j['discharge_date'] ?? '',
        claimedAmount: (j['claimed_amount'] ?? 0).toDouble(),
        approvedAmount: (j['approved_amount'] ?? 0).toDouble(),
        status: j['status'] ?? 'draft',
        readinessScore: j['readiness_score'] ?? 0,
        issuesCount: j['issues_count'] ?? 0,
        notes: j['notes'] ?? '',
        documentCount: j['document_count'] ?? 0,
        latestAuditId: j['latest_audit_id'],
        updatedAt: j['updated_at'] ?? '',
      );
}

class ClaimDocumentRecord {
  final String id;
  final String claimId;
  final String filename;
  final String contentType;
  final int fileSize;
  final String category;
  final String processingStatus;
  final String ocrEngineUsed;
  final String extractedPreview;

  const ClaimDocumentRecord({
    required this.id,
    required this.claimId,
    required this.filename,
    required this.contentType,
    required this.fileSize,
    required this.category,
    required this.processingStatus,
    required this.ocrEngineUsed,
    required this.extractedPreview,
  });

  String get sizeLabel {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  factory ClaimDocumentRecord.fromJson(Map<String, dynamic> j) =>
      ClaimDocumentRecord(
        id: j['id'] ?? '',
        claimId: j['claim_id'] ?? '',
        filename: j['filename'] ?? '',
        contentType: j['content_type'] ?? '',
        fileSize: j['file_size'] ?? 0,
        category: j['category'] ?? 'other',
        processingStatus: j['processing_status'] ?? 'uploaded',
        ocrEngineUsed: j['ocr_engine_used'] ?? '',
        extractedPreview: j['extracted_preview'] ?? '',
      );
}

class AuditFindingRecord {
  final String id;
  final String severity;
  final String category;
  final String title;
  final String explanation;
  final String evidence;
  final String documentReference;
  final String policyClause;
  final double financialImpact;
  final String recommendation;

  const AuditFindingRecord({
    required this.id,
    required this.severity,
    required this.category,
    required this.title,
    required this.explanation,
    required this.evidence,
    required this.documentReference,
    required this.policyClause,
    required this.financialImpact,
    required this.recommendation,
  });

  factory AuditFindingRecord.fromJson(Map<String, dynamic> j) =>
      AuditFindingRecord(
        id: j['id'] ?? '',
        severity: j['severity'] ?? 'warning',
        category: j['category'] ?? '',
        title: j['title'] ?? '',
        explanation: j['explanation'] ?? '',
        evidence: j['evidence'] ?? '',
        documentReference: j['document_reference'] ?? '',
        policyClause: j['policy_clause'] ?? '',
        financialImpact: (j['financial_impact'] ?? 0).toDouble(),
        recommendation: j['recommendation'] ?? '',
      );
}

class AuditRunRecord {
  final String id;
  final String claimId;
  final int version;
  final String status;
  final String policyVerificationStatus;
  final String currentStage;
  final int progressPercent;
  final String aiProviderUsed;
  final String readinessLabel;
  final int readinessScore;
  final double claimedAmount;
  final double estimatedApprovedAmount;
  final double totalDiscrepancyAmount;
  final String summary;
  final String errorMessage;
  final List<AuditFindingRecord> criticalIssues;
  final List<AuditFindingRecord> warnings;
  final List<AuditFindingRecord> missingDocuments;
  final List<AuditFindingRecord> policyViolations;
  final List<AuditFindingRecord> billingDiscrepancies;
  final List<AuditFindingRecord> crossDocumentInconsistencies;
  final List<AuditFindingRecord> passedChecks;
  final List<Map<String, dynamic>> retrievedClauses;
  final String generatedAt;

  const AuditRunRecord({
    required this.id,
    required this.claimId,
    required this.version,
    required this.status,
    this.policyVerificationStatus = 'unverified_policy_missing',
    required this.currentStage,
    required this.progressPercent,
    required this.aiProviderUsed,
    required this.readinessLabel,
    required this.readinessScore,
    required this.claimedAmount,
    required this.estimatedApprovedAmount,
    required this.totalDiscrepancyAmount,
    required this.summary,
    required this.errorMessage,
    required this.criticalIssues,
    required this.warnings,
    required this.missingDocuments,
    required this.policyViolations,
    required this.billingDiscrepancies,
    required this.crossDocumentInconsistencies,
    required this.passedChecks,
    required this.retrievedClauses,
    required this.generatedAt,
  });

  static List<AuditFindingRecord> _parseFindings(dynamic list) {
    if (list is! List) return const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AuditFindingRecord.fromJson)
        .toList();
  }

  factory AuditRunRecord.fromJson(Map<String, dynamic> j) {
    final res = j['result'] as Map<String, dynamic>? ?? const {};
    return AuditRunRecord(
      id: j['id'] ?? '',
      claimId: j['claim_id'] ?? '',
      version: j['version'] ?? 1,
      status: j['status'] ?? 'completed',
      policyVerificationStatus:
          j['policy_verification_status'] ?? res['policy_verification_status'] ?? 'unverified_policy_missing',
      currentStage: j['current_stage'] ?? '',
      progressPercent: j['progress_percent'] ?? 0,
      aiProviderUsed: j['ai_provider_used'] ?? 'deterministic_local',
      readinessLabel: j['readiness_label'] ?? res['readiness_label'] ?? 'Pending',
      readinessScore: j['readiness_score'] ?? res['readiness_score'] ?? 0,
      claimedAmount: (j['claimed_amount'] ?? res['claimed_amount'] ?? 0).toDouble(),
      estimatedApprovedAmount:
          (j['estimated_approved_amount'] ?? res['estimated_approved_amount'] ?? 0)
              .toDouble(),
      totalDiscrepancyAmount: (res['total_discrepancy_amount'] ?? 0).toDouble(),
      summary: j['summary'] ?? res['summary'] ?? '',
      errorMessage: j['error_message'] ?? '',
      criticalIssues: _parseFindings(res['critical_issues']),
      warnings: _parseFindings(res['warnings']),
      missingDocuments: _parseFindings(res['missing_documents']),
      policyViolations: _parseFindings(res['policy_violations']),
      billingDiscrepancies: _parseFindings(res['billing_discrepancies']),
      crossDocumentInconsistencies:
          _parseFindings(res['cross_document_inconsistencies']),
      passedChecks: _parseFindings(res['passed_checks']),
      retrievedClauses: (res['retrieved_policy_clauses'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .toList() ??
          const [],
      generatedAt: res['generated_at'] ?? j['completed_at'] ?? '',
    );
  }
}

class DashboardStatsRecord {
  final int totalAudits;
  final int activeClaims;
  final int readyClaims;
  final int issuesDetected;
  final double totalClaimedAmount;
  final double totalApprovedAmount;
  final double totalDiscrepancyAmount;
  final int averageReadinessScore;
  final Map<String, int> claimsByType;
  final List<ClaimRecord> recentClaims;
  final Map<String, dynamic> aiProviderStatus;

  const DashboardStatsRecord({
    required this.totalAudits,
    required this.activeClaims,
    required this.readyClaims,
    required this.issuesDetected,
    required this.totalClaimedAmount,
    required this.totalApprovedAmount,
    required this.totalDiscrepancyAmount,
    required this.averageReadinessScore,
    required this.claimsByType,
    required this.recentClaims,
    required this.aiProviderStatus,
  });

  factory DashboardStatsRecord.empty() => const DashboardStatsRecord(
        totalAudits: 0,
        activeClaims: 0,
        readyClaims: 0,
        issuesDetected: 0,
        totalClaimedAmount: 0,
        totalApprovedAmount: 0,
        totalDiscrepancyAmount: 0,
        averageReadinessScore: 0,
        claimsByType: {'hospital': 0, 'opd': 0, 'dental': 0},
        recentClaims: [],
        aiProviderStatus: {},
      );

  factory DashboardStatsRecord.fromJson(Map<String, dynamic> j) =>
      DashboardStatsRecord(
        totalAudits: j['total_audits'] ?? 0,
        activeClaims: j['active_claims'] ?? 0,
        readyClaims: j['ready_claims'] ?? 0,
        issuesDetected: j['issues_detected'] ?? 0,
        totalClaimedAmount: (j['total_claimed_amount'] ?? 0).toDouble(),
        totalApprovedAmount: (j['total_approved_amount'] ?? 0).toDouble(),
        totalDiscrepancyAmount: (j['total_discrepancy_amount'] ?? 0).toDouble(),
        averageReadinessScore: j['average_readiness_score'] ?? 0,
        claimsByType: (j['claims_by_type'] as Map<String, dynamic>?)
                ?.map((k, v) => MapEntry(k, (v as num).toInt())) ??
            const {'hospital': 0, 'opd': 0, 'dental': 0},
        recentClaims: (j['recent_claims'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(ClaimRecord.fromJson)
                .toList() ??
            const [],
        aiProviderStatus:
            (j['ai_provider_status'] as Map<String, dynamic>?) ?? const {},
      );
}

class NotificationRecord {
  final String id;
  final String title;
  final String message;
  final String kind;
  final bool isRead;
  final String? claimId;

  const NotificationRecord({
    required this.id,
    required this.title,
    required this.message,
    required this.kind,
    required this.isRead,
    this.claimId,
  });

  factory NotificationRecord.fromJson(Map<String, dynamic> j) =>
      NotificationRecord(
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        message: j['message'] ?? '',
        kind: j['kind'] ?? 'info',
        isRead: j['is_read'] ?? false,
        claimId: j['claim_id'],
      );
}
