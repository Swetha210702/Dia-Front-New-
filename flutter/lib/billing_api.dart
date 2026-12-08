import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'commercial_catalog.dart';
import 'generation_api.dart' show TokenProvider;
import 'workspace.dart';
import 'forms.dart' show message;

/// Payment creation belongs to a trusted service; the client never grants credits.
class BillingApi {
  BillingApi(this.endpoint, this.token, {http.Client? client})
    : _client = client ?? http.Client();
  static const configuredEndpoint = String.fromEnvironment(
    'DIA_BILLING_ENDPOINT',
  );
  static bool get configured =>
      Uri.tryParse(configuredEndpoint)?.scheme == 'https';
  final Uri endpoint;
  final TokenProvider token;
  final http.Client _client;
  Future<Uri> checkout(String workspaceId, {String? tier, int? credits}) async {
    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty) {
      throw StateError('A secure billing service is required.');
    }
    if ((tier == null) == (credits == null) ||
        (tier != null && !subscriptionPlans.containsKey(tier)) ||
        (credits != null && !creditPacks.containsKey(credits))) {
      throw ArgumentError('Choose a valid subscription or credit pack.');
    }
    final bearer = await token().timeout(const Duration(seconds: 15));
    if (bearer == null || bearer.isEmpty) {
      throw StateError('Sign in before purchasing.');
    }
    final request = http.Request('POST', endpoint)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $bearer',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      })
      ..body = jsonEncode({
        'workspaceId': workspaceId,
        'operation': tier != null
            ? 'subscription.checkout'
            : 'credits.checkout',
        'tier': ?tier,
        'credits': ?credits,
      });
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Checkout is unavailable. Please try again later.');
    }
    final result = record(jsonDecode(response.body)),
        url = Uri.tryParse(label(result['checkoutUrl']));
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      throw StateError('The billing service did not return a secure checkout.');
    }
    return url;
  }

  void close() => _client.close();
}

Future<void> openBillingCheckout(
  BuildContext context,
  Workspace workspace, {
  String? tier,
  int? credits,
}) async {
  if (!workspace.isOwner || workspace.preview) {
    message(context, 'Sign in as the practice owner to manage purchases.');
    return;
  }
  final user = FirebaseAuth.instance.currentUser;
  if (user?.uid != workspace.uid) {
    message(context, 'Sign in again to continue.');
    return;
  }
  final api = BillingApi(
    Uri.parse(BillingApi.configuredEndpoint),
    () => user!.getIdToken(),
  );
  try {
    final url = await api.checkout(
      workspace.workspaceId,
      tier: tier,
      credits: credits,
    );
    if (!await launchUrl(url, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      message(context, 'Could not open secure checkout.');
    }
  } catch (_) {
    if (context.mounted) {
      message(context, 'Checkout is unavailable. Please try again later.');
    }
  } finally {
    api.close();
  }
}

/// Preserve the subscription review workflow without inventing a paid invoice.
Future<void> reviewBillingCheckout(
  BuildContext context,
  Workspace workspace, {
  String? tier,
  int? credits,
}) async {
  if (!workspace.isOwner) return;
  final price = tier != null
      ? subscriptionPlans[tier]?.price
      : creditPacks[credits]?.price;
  final included = tier != null
      ? subscriptionPlans[tier]?.credits
      : creditPacks[credits]?.credits;
  if (price == null || included == null) return;
  final approved = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        tier == null ? 'Review credit top-up' : 'Review subscription',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tier ?? '+$credits credits',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Text(
              '₹$price${tier == null ? '' : ' / month'}',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text('$included credits · 1 credit per completed output'),
            const SizedBox(height: 16),
            Text(
              'Current practice balance: ${workspace.get('entitlements/current')['credits'] ?? 0} credits',
            ),
            const SizedBox(height: 12),
            const Text(
              'Your balance updates after payment is confirmed. Editing and downloading existing plans do not use another credit.',
            ),
            if (!BillingApi.configured) ...[
              const SizedBox(height: 16),
              const Text(
                'Online payments are not available yet. Your current balance is unchanged.',
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: BillingApi.configured
              ? () => Navigator.pop(context, true)
              : null,
          child: const Text('Continue to payment'),
        ),
      ],
    ),
  );
  if (approved == true && context.mounted) {
    await openBillingCheckout(context, workspace, tier: tier, credits: credits);
  }
}
