import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EmailOtpResult {
  final bool success;
  final String? message;
  final String? accessToken;
  final String? verifiedEmail;

  const EmailOtpResult({
    required this.success,
    this.message,
    this.accessToken,
    this.verifiedEmail,
  });
}

/// Handles Supabase 6-digit Email OTP sending and verification.
class EmailOtpService {
  static final RegExp strictEmailRegex = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)*\.[a-zA-Z]{2,}$",
  );

  static bool isValidEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty || trimmed.contains(' ')) return false;
    return strictEmailRegex.hasMatch(trimmed);
  }

  SupabaseClient? _tryGetClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Sends a 6-digit Email OTP via Supabase Auth.
  Future<EmailOtpResult> sendOtp(String email) async {
    final trimmed = email.trim();
    if (!isValidEmail(trimmed)) {
      return const EmailOtpResult(
        success: false,
        message: 'Please enter a valid email address.',
      );
    }

    final client = _tryGetClient();
    if (client == null) {
      return const EmailOtpResult(
        success: false,
        message:
            'Supabase is not configured. Please update SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in .env.',
      );
    }

    try {
      await client.auth.signInWithOtp(
        email: trimmed,
        shouldCreateUser: true,
      );
      return EmailOtpResult(
        success: true,
        verifiedEmail: trimmed,
      );
    } on AuthException catch (e) {
      debugPrint('[EmailOtpService] sendOtp AuthException: ${e.message}');
      return EmailOtpResult(
        success: false,
        message: e.message.isNotEmpty
            ? e.message
            : 'Unable to send OTP. Please try again.',
      );
    } on SocketException {
      return const EmailOtpResult(
        success: false,
        message: 'Network error. Please check your internet connection.',
      );
    } catch (e) {
      debugPrint('[EmailOtpService] sendOtp error: $e');
      return const EmailOtpResult(
        success: false,
        message: 'Failed to send verification code. Please try again.',
      );
    }
  }

  /// Verifies the 6-digit Email OTP token via Supabase Auth.
  Future<EmailOtpResult> verifyOtp({
    required String email,
    required String token,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedToken = token.trim();

    if (trimmedToken.length != 6) {
      return const EmailOtpResult(
        success: false,
        message: 'Please enter the complete 6-digit OTP code.',
      );
    }

    final client = _tryGetClient();
    if (client == null) {
      return const EmailOtpResult(
        success: false,
        message:
            'Supabase is not configured. Please update SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in .env.',
      );
    }

    try {
      final res = await client.auth.verifyOTP(
        type: OtpType.email,
        email: trimmedEmail,
        token: trimmedToken,
      );

      if (res.session != null && res.user != null) {
        return EmailOtpResult(
          success: true,
          accessToken: res.session!.accessToken,
          verifiedEmail: res.user!.email ?? trimmedEmail,
        );
      }

      return const EmailOtpResult(
        success: false,
        message: 'Invalid or expired OTP. Please try again.',
      );
    } on AuthException catch (e) {
      debugPrint('[EmailOtpService] verifyOtp AuthException: ${e.message}');
      return EmailOtpResult(
        success: false,
        message: e.message.isNotEmpty
            ? e.message
            : 'Invalid or expired OTP. Please try again.',
      );
    } on SocketException {
      return const EmailOtpResult(
        success: false,
        message: 'Network error. Please check your internet connection.',
      );
    } catch (e) {
      debugPrint('[EmailOtpService] verifyOtp error: $e');
      return const EmailOtpResult(
        success: false,
        message: 'Invalid or expired OTP. Please try again.',
      );
    }
  }
}
