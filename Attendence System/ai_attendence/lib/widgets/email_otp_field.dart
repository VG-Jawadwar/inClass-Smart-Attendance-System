import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_theme.dart';
import '../services/email_otp_service.dart';

/// Reusable Email input + Supabase 6-digit Email OTP verification component
/// shared across Student and Faculty registration flows.
class EmailOtpField extends StatefulWidget {
  final TextEditingController controller;
  final bool isVerified;
  final void Function(bool verified, {String? email, String? accessToken})
      onVerificationChanged;
  final String label;
  final String hint;
  final FormFieldValidator<String>? validator;
  final EmailOtpService? otpService;
  final bool useUppercaseLabel;
  final String? externalError;

  const EmailOtpField({
    super.key,
    required this.controller,
    required this.isVerified,
    required this.onVerificationChanged,
    this.label = "College Email *",
    this.hint = "e.g. student@college.edu",
    this.validator,
    this.otpService,
    this.useUppercaseLabel = false,
    this.externalError,
  });

  @override
  State<EmailOtpField> createState() => _EmailOtpFieldState();
}

class _EmailOtpFieldState extends State<EmailOtpField> {
  late final EmailOtpService _otpService;
  late final List<TextEditingController> _otpControllers;
  late final List<FocusNode> _otpFocusNodes;

  bool _isValidEmail = false;
  bool _otpSent = false;
  bool _isSendingOtp = false;
  bool _isVerifyingOtp = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _statusError;
  String? _statusInfo;

  @override
  void initState() {
    super.initState();
    _otpService = widget.otpService ?? EmailOtpService();
    _otpControllers = List.generate(6, (_) => TextEditingController());
    _otpFocusNodes = List.generate(6, (_) => FocusNode());
    _isValidEmail = EmailOtpService.isValidEmail(widget.controller.text);
    widget.controller.addListener(_onEmailChanged);
  }

  @override
  void didUpdateWidget(covariant EmailOtpField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onEmailChanged);
      widget.controller.addListener(_onEmailChanged);
      _isValidEmail = EmailOtpService.isValidEmail(widget.controller.text);
    }
    if (widget.isVerified && _otpSent) {
      _otpSent = false;
      _cooldownTimer?.cancel();
      _cooldownSeconds = 0;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onEmailChanged);
    _cooldownTimer?.cancel();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _onEmailChanged() {
    final nextValid = EmailOtpService.isValidEmail(widget.controller.text);
    if (nextValid != _isValidEmail || _statusError != null) {
      setState(() {
        _isValidEmail = nextValid;
        if (!nextValid && _otpSent && !widget.isVerified) {
          _otpSent = false;
          _clearOtpBoxes();
        }
        _statusError = null;
      });
    }
  }

  void _clearOtpBoxes() {
    for (final c in _otpControllers) {
      c.clear();
    }
  }

  String get _currentOtpCode =>
      _otpControllers.map((c) => c.text.trim()).join();

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _handleSendOtp({bool isResend = false}) async {
    final email = widget.controller.text.trim();
    if (!EmailOtpService.isValidEmail(email) || _isSendingOtp) return;

    setState(() {
      _isSendingOtp = true;
      _statusError = null;
      _statusInfo = null;
    });

    final result = await _otpService.sendOtp(email);
    if (!mounted) return;

    if (result.success) {
      _clearOtpBoxes();
      setState(() {
        _isSendingOtp = false;
        _otpSent = true;
        _statusInfo = isResend
            ? "A new 6-digit OTP has been sent to $email"
            : "6-digit OTP sent to $email";
      });
      _startCooldown();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _otpFocusNodes.isNotEmpty) {
          _otpFocusNodes.first.requestFocus();
        }
      });
    } else {
      setState(() {
        _isSendingOtp = false;
        _statusError = result.message ?? "Failed to send OTP.";
      });
    }
  }

  Future<void> _handleVerifyOtp() async {
    if (_isVerifyingOtp) return;
    final code = _currentOtpCode;
    if (code.length != 6) {
      setState(() {
        _statusError = "Please enter the complete 6-digit OTP.";
      });
      return;
    }

    setState(() {
      _isVerifyingOtp = true;
      _statusError = null;
    });

    final email = widget.controller.text.trim();
    final result = await _otpService.verifyOtp(email: email, token: code);
    if (!mounted) return;

    if (result.success) {
      _cooldownTimer?.cancel();
      _clearOtpBoxes();
      setState(() {
        _isVerifyingOtp = false;
        _otpSent = false;
        _cooldownSeconds = 0;
        _statusError = null;
        _statusInfo = null;
      });
      widget.onVerificationChanged(
        true,
        email: result.verifiedEmail ?? email,
        accessToken: result.accessToken,
      );
    } else {
      setState(() {
        _isVerifyingOtp = false;
        _statusError =
            result.message ?? "Invalid or expired OTP. Please try again.";
      });
      widget.onVerificationChanged(false);
    }
  }

  void _handleChangeEmail() {
    _cooldownTimer?.cancel();
    _clearOtpBoxes();
    setState(() {
      _otpSent = false;
      _cooldownSeconds = 0;
      _statusError = null;
      _statusInfo = null;
    });
    widget.onVerificationChanged(false);
  }

  void _handleOtpDigitChanged(int index, String value) {
    final digitsOnly = value.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length > 1) {
      // Full or partial paste support across boxes
      final chars = digitsOnly.split('');
      for (int i = 0; i < 6; i++) {
        _otpControllers[i].text = i < chars.length ? chars[i] : '';
      }
      final nextFocusIdx = chars.length >= 6 ? 5 : chars.length.clamp(0, 5);
      _otpFocusNodes[nextFocusIdx].requestFocus();
      if (_currentOtpCode.length == 6) {
        _handleVerifyOtp();
      } else {
        setState(() => _statusError = null);
      }
      return;
    }

    if (digitsOnly.isNotEmpty) {
      if (_otpControllers[index].text != digitsOnly) {
        _otpControllers[index].text = digitsOnly;
        _otpControllers[index].selection = const TextSelection.collapsed(offset: 1);
      }
      if (index < 5) {
        _otpFocusNodes[index + 1].requestFocus();
      } else {
        _otpFocusNodes[index].unfocus();
      }
      if (_currentOtpCode.length == 6) {
        _handleVerifyOtp();
      } else {
        setState(() => _statusError = null);
      }
    } else {
      setState(() => _statusError = null);
    }
  }

  KeyEventResult _handleOtpKeyEvent(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _otpControllers[index].text.isEmpty &&
        index > 0) {
      _otpControllers[index - 1].clear();
      _otpFocusNodes[index - 1].requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final displayError = _statusError ?? widget.externalError;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label row + Verified indicator / Change action
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.useUppercaseLabel ? widget.label.toUpperCase() : widget.label,
              style: widget.useUppercaseLabel
                  ? AppTheme.labelUppercase(context)
                  : TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.getTextPrimary(context),
                    ),
            ),
            if (widget.isVerified)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: const Key('email_verified_badge'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.getStatusPresentBg(context),
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                      border: Border.all(
                        color: AppTheme.presentGreen.withOpacity(0.35),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: AppTheme.presentGreen,
                        ),
                        SizedBox(width: 4),
                        Text(
                          "Verified",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.presentGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    key: const Key('email_change_button'),
                    onTap: _handleChangeEmail,
                    child: Text(
                      "Change",
                      style: AppTheme.bodySm(context, color: AppTheme.primary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 6),

        // Email TextFormField + Conditional Verify Button
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('registration_email_field'),
                controller: widget.controller,
                enabled: !widget.isVerified,
                readOnly: widget.isVerified,
                keyboardType: TextInputType.emailAddress,
                style: AppTheme.bodyMd(
                  context,
                  color: widget.isVerified
                      ? AppTheme.getTextSecondary(context)
                      : AppTheme.getTextPrimary(context),
                ),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  prefixIcon: Icon(
                    widget.isVerified
                        ? Icons.mark_email_read_outlined
                        : Icons.email_outlined,
                    color: widget.isVerified
                        ? AppTheme.presentGreen
                        : AppTheme.primary,
                    size: 20,
                  ),
                ),
                validator: widget.validator ??
                    (v) {
                      if (v == null || v.trim().isEmpty) {
                        return "Please enter your email address";
                      }
                      if (!EmailOtpService.isValidEmail(v.trim())) {
                        return "Please enter a valid email address";
                      }
                      return null;
                    },
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: (!widget.isVerified && _isValidEmail)
                  ? Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.90, end: 1.0)
                                .animate(CurvedAnimation(
                                  parent: anim,
                                  curve: Curves.easeOutBack,
                                )),
                            child: child,
                          ),
                        ),
                        child: SizedBox(
                          key: ValueKey('verify_btn_${_otpSent}_$_isSendingOtp'),
                          height: 52,
                          child: ElevatedButton(
                            key: const Key('email_verify_button'),
                            onPressed:
                                _isSendingOtp ? null : () => _handleSendOtp(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size(78, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 0,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusMd),
                              ),
                            ),
                            child: _isSendingOtp
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _otpSent ? "Sent" : "Verify",
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),

        // 6-Digit OTP Verification Card (smoothly expands on send & collapses on verify)
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SizeTransition(
                sizeFactor: anim,
                axisAlignment: -1.0,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                  child: child,
                ),
              ),
            ),
            child: (_otpSent && !widget.isVerified)
                ? Container(
                    key: const Key('otp_verification_section'),
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: dark
                        ? Colors.white.withOpacity(0.06)
                        : Colors.white.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(
                      color: AppTheme.primary.withOpacity(0.30),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_statusInfo != null) ...[
                        Text(
                          _statusInfo!,
                          style: AppTheme.bodySm(
                            context,
                            color: AppTheme.primary,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        "ENTER 6-DIGIT OTP",
                        style: AppTheme.labelUppercase(context),
                      ),
                      const SizedBox(height: 8),

                      // 6 Single-Digit OTP Boxes
                      Row(
                        children: List.generate(6, (index) {
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: index < 5 ? 6 : 0,
                              ),
                              child: Focus(
                                onKeyEvent: (_, event) =>
                                    _handleOtpKeyEvent(index, event),
                                child: TextField(
                                  key: Key('otp_digit_$index'),
                                  controller: _otpControllers[index],
                                  focusNode: _otpFocusNodes[index],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: AppTheme.bodyMd(context).copyWith(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  decoration: InputDecoration(
                                    counterText: "",
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 2,
                                    ),
                                    filled: true,
                                    fillColor: dark
                                        ? Colors.white.withOpacity(0.08)
                                        : Colors.white.withOpacity(0.80),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide(
                                        color: AppTheme.getBorder(context),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                        color: AppTheme.primary,
                                        width: 1.6,
                                      ),
                                    ),
                                  ),
                                  onChanged: (val) =>
                                      _handleOtpDigitChanged(index, val),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),

                      // Verify OTP + Resend OTP buttons
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: ElevatedButton(
                                key: const Key('verify_otp_button'),
                                onPressed:
                                    _isVerifyingOtp ? null : _handleVerifyOtp,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  minimumSize: const Size(0, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 0,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusSm,
                                    ),
                                  ),
                                ),
                                child: _isVerifyingOtp
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          "Verify OTP",
                                          maxLines: 1,
                                          softWrap: false,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            key: const Key('resend_otp_button'),
                            onPressed: (_cooldownSeconds > 0 || _isSendingOtp)
                                ? null
                                : () => _handleSendOtp(isResend: true),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              _cooldownSeconds > 0
                                  ? "Resend (${_cooldownSeconds}s)"
                                  : "Resend OTP",
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _cooldownSeconds > 0
                                    ? AppTheme.getTextMuted(context)
                                    : AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('otp_hidden')),
          ),
        ),

        // Inline Error Message
        if (displayError != null && displayError.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 15,
                color: AppTheme.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  displayError,
                  key: const Key('email_otp_error_text'),
                  style: AppTheme.bodySm(context, color: AppTheme.error)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
