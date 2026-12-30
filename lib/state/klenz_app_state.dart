import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/klenz_models.dart';
import '../services/api_client.dart';

class KlenzAppState extends ChangeNotifier {
  final KlenzApiClient api = KlenzApiClient();

  bool initialized = false;
  bool isLoading = false;
  String? lastError;

  KlenzUser? currentUser;
  DashboardStatsRecord stats = DashboardStatsRecord.empty();
  List<ClaimRecord> claims = [];
  List<ClaimDocumentRecord> allDocuments = [];
  List<NotificationRecord> notifications = [];
  List<Map<String, dynamic>> insuranceProviders = [];

  bool get isAuthenticated => currentUser != null && api.hasToken;
  String get apiBaseUrl => api.baseUrl;

  Future<void> bootstrap() async {
    await api.init();
    if (api.hasToken) {
      try {
        await refreshProfileAndData();
      } catch (_) {
        // Token expired or backend unreachable on splash; let user sign in cleanly
        await api.setToken(null);
        currentUser = null;
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> setApiBaseUrl(String url) async {
    await api.setBaseUrl(url);
    notifyListeners();
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    String phone = '',
    String policyHolderId = '',
    String insuranceProvider = 'Jubilee Life Insurance',
    bool termsAccepted = true,
  }) async {
    _setBusy(true);
    try {
      final res = await api.post('/auth/register', body: {
        'full_name': fullName,
        'email': email,
        'password': password,
        'confirm_password': confirmPassword,
        'phone': phone,
        'policy_holder_id': policyHolderId,
        'insurance_provider': insuranceProvider,
        'terms_accepted': termsAccepted,
      });
      await api.setToken(res['access_token'], refreshToken: res['refresh_token']);
      currentUser = KlenzUser.fromJson(res['user']);
      await refreshAll();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> login({required String email, required String password}) async {
    _setBusy(true);
    try {
      final res = await api.post('/auth/login', body: {
        'email': email,
        'password': password,
      });
      await api.setToken(res['access_token'], refreshToken: res['refresh_token']);
      currentUser = KlenzUser.fromJson(res['user']);
      await refreshAll();
    } finally {
      _setBusy(false);
    }
  }

  Future<List<Map<String, dynamic>>> fetchPolicyProviders() async {
    final res = await api.get('/policies/providers') as List;
    insuranceProviders = res.whereType<Map<String, dynamic>>().toList();
    notifyListeners();
    return insuranceProviders;
  }

  Future<List<Map<String, dynamic>>> fetchPolicyProducts(String providerId) async {
    final res = await api.get('/policies/products?provider_id=$providerId') as List;
    return res.whereType<Map<String, dynamic>>().toList();
  }

  Future<String> forgotPassword(String email) async {
    final res = await api.post('/auth/forgot-password', body: {'email': email});
    return res['message']?.toString() ?? 'Password reset request sent.';
  }

  Future<void> logout() async {
    await api.setToken(null);
    currentUser = null;
    claims = [];
    allDocuments = [];
    notifications = [];
    stats = DashboardStatsRecord.empty();
    notifyListeners();
  }

  Future<void> refreshProfileAndData() async {
    final me = await api.get('/auth/me');
    currentUser = KlenzUser.fromJson(me);
    await refreshAll();
  }

  Future<void> refreshAll() async {
    if (!api.hasToken) return;
    lastError = null;
    try {
      final results = await Future.wait([
        api.get('/dashboard/stats'),
        api.get('/claims'),
        api.get('/documents'),
        api.get('/notifications'),
      ]);
      stats = DashboardStatsRecord.fromJson(results[0]);
      claims = (results[1] as List)
          .whereType<Map<String, dynamic>>()
          .map(ClaimRecord.fromJson)
          .toList();
      allDocuments = (results[2] as List)
          .whereType<Map<String, dynamic>>()
          .map(ClaimDocumentRecord.fromJson)
          .toList();
      notifications = (results[3] as List)
          .whereType<Map<String, dynamic>>()
          .map(NotificationRecord.fromJson)
          .toList();
      notifyListeners();
    } catch (e) {
      lastError = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateProfile(Map<String, dynamic> fields) async {
    final res = await api.put('/auth/me', body: fields);
    currentUser = KlenzUser.fromJson(res);
    notifyListeners();
  }

  Future<ClaimRecord> createClaim(Map<String, dynamic> payload) async {
    final res = await api.post('/claims', body: payload);
    final claim = ClaimRecord.fromJson(res);
    await refreshAll();
    return claim;
  }

  Future<ClaimRecord> updateClaim(String id, Map<String, dynamic> payload) async {
    final res = await api.put('/claims/$id', body: payload);
    final claim = ClaimRecord.fromJson(res);
    await refreshAll();
    return claim;
  }

  Future<void> deleteClaim(String id) async {
    await api.delete('/claims/$id');
    await refreshAll();
  }

  Future<List<ClaimDocumentRecord>> getClaimDocuments(String claimId) async {
    final res = await api.get('/claims/$claimId/documents') as List;
    return res
        .whereType<Map<String, dynamic>>()
        .map(ClaimDocumentRecord.fromJson)
        .toList();
  }

  Future<ClaimDocumentRecord> uploadDocument({
    required String claimId,
    required String filename,
    required Uint8List bytes,
    required String category,
  }) async {
    final res = await api.uploadMultipart(
      path: '/claims/$claimId/documents',
      filename: filename,
      bytes: bytes,
      category: category,
    );
    final doc = ClaimDocumentRecord.fromJson(res);
    await refreshAll();
    return doc;
  }

  Future<void> deleteDocument(String docId) async {
    await api.delete('/documents/$docId');
    await refreshAll();
  }

  Future<AuditRunRecord> startAudit(String claimId) async {
    final res = await api.post('/claims/$claimId/audits');
    final audit = AuditRunRecord.fromJson(res);
    await refreshAll();
    return audit;
  }

  Future<AuditRunRecord> getAudit(String auditId) async {
    final res = await api.get('/audits/$auditId');
    return AuditRunRecord.fromJson(res);
  }

  Future<List<AuditRunRecord>> getClaimAudits(String claimId) async {
    final res = await api.get('/claims/$claimId/audits') as List;
    return res
        .whereType<Map<String, dynamic>>()
        .map(AuditRunRecord.fromJson)
        .toList();
  }

  Future<Uint8List> downloadAuditReportBytes(String auditId, {required bool pdf}) {
    final ext = pdf ? 'pdf' : 'json';
    return api.downloadBytes('/audits/$auditId/report/$ext');
  }

  Future<void> markNotificationRead(String notifId) async {
    await api.post('/notifications/$notifId/read');
    await refreshAll();
  }

  // ---- Admin Panel API ----
  Future<Map<String, dynamic>> getAdminOverview() async {
    return Map<String, dynamic>.from(await api.get('/admin/overview') as Map);
  }

  Future<List<Map<String, dynamic>>> getAdminUsers({String search = ''}) async {
    final q = search.trim().isEmpty ? '' : '?search=${Uri.encodeQueryComponent(search.trim())}';
    final res = await api.get('/admin/users$q') as List;
    return res.whereType<Map<String, dynamic>>().toList();
  }

  Future<void> deleteAdminUser(String userId) async {
    await api.delete('/admin/users/$userId');
    await refreshAll();
  }

  Future<List<Map<String, dynamic>>> getAdminClaims() async {
    final res = await api.get('/admin/claims') as List;
    return res.whereType<Map<String, dynamic>>().toList();
  }

  Future<void> deleteAdminClaim(String claimId) async {
    await api.delete('/admin/claims/$claimId');
    await refreshAll();
  }

  // ---- Billing & Safepay API ----
  Future<Map<String, dynamic>> getBillingStatus() async {
    return Map<String, dynamic>.from(await api.get('/billing/status') as Map);
  }

  Future<List<Map<String, dynamic>>> getBillingHistory() async {
    final res = await api.get('/billing/history') as List;
    return res.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> createSafepayCheckout() async {
    return Map<String, dynamic>.from(await api.post('/billing/safepay/checkout') as Map);
  }

  Future<Map<String, dynamic>> verifySafepayPayment(String trackerToken) async {
    final res = Map<String, dynamic>.from(
      await api.post('/billing/safepay/verify', body: {'tracker_token': trackerToken}) as Map,
    );
    await refreshProfileAndData();
    return res;
  }

  void _setBusy(bool val) {
    isLoading = val;
    lastError = null;
    notifyListeners();
  }
}

class KlenzScope extends InheritedNotifier<KlenzAppState> {
  const KlenzScope({
    super.key,
    required KlenzAppState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static KlenzAppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<KlenzScope>();
    assert(scope != null, 'KlenzScope not found in widget tree');
    return scope!.notifier!;
  }
}
