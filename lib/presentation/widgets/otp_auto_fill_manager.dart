import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sms_autofill/sms_autofill.dart';

class OtpAutoFillManager extends StatefulWidget {
  final List<TextEditingController> otpControllers;
  final ValueChanged<String> onCodeReceived; // called when code auto-received
  final VoidCallback? onTimeout;
  final int timeoutSeconds;

  const OtpAutoFillManager({
    Key? key,
    required this.otpControllers,
    required this.onCodeReceived,
    this.onTimeout,
    this.timeoutSeconds = 60,
  }) : super(key: key);

  @override
  _OtpAutoFillManagerState createState() => _OtpAutoFillManagerState();
}

class _OtpAutoFillManagerState extends State<OtpAutoFillManager> with CodeAutoFill {
  Timer? _timer;
  int _secondsLeft = 0;
  bool _listening = false;
  bool _disposed = false; // extra guard

  @override
  void initState() {
    super.initState();
    _startListeningAndTimer();
  }

  Future<void> _startListeningAndTimer() async {
    // start listening for SMS user-consent
    try {
      debugPrint('[OtpAutoFillManager] starting listenForCode...');
      await SmsAutoFill().listenForCode;
      if (!mounted) return; // VERY IMPORTANT: stop if widget removed
      setState(() => _listening = true);
      debugPrint('[OtpAutoFillManager] listenForCode started.');
    } on PlatformException catch (e) {
      debugPrint('[OtpAutoFillManager] listenForCode PlatformException: $e');
      if (mounted) setState(() => _listening = false);
    } catch (e) {
      debugPrint('[OtpAutoFillManager] listenForCode error: $e');
      if (mounted) setState(() => _listening = false);
    }

    // start timeout timer
    _timer?.cancel();
    _secondsLeft = widget.timeoutSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      // guard mounted before making UI updates
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 0) {
        t.cancel();
        _onTimeout();
        return;
      }
      setState(() => _secondsLeft -= 1);
    });
  }

  void _onTimeout() {
    // stop listening safely
    _stopListening();
    // notify parent if provided
    try {
      widget.onTimeout?.call();
    } catch (e) {
      debugPrint('[OtpAutoFillManager] onTimeout callback error: $e');
    }
  }

  @override
  void codeUpdated() {
    // CodeAutoFill mixin sets `code` when an SMS is delivered
    if (!mounted) return;
    if (code == null) return;
    final incoming = code!;
    debugPrint('[OtpAutoFillManager] codeUpdated -> $incoming');

    // Fill controllers (guard length)
    for (int i = 0; i < widget.otpControllers.length && i < incoming.length; i++) {
      widget.otpControllers[i].text = incoming[i];
    }

    // stop timer & listener
    _timer?.cancel();
    _stopListening();

    // notify parent for automatic verification (in try/catch)
    try {
      widget.onCodeReceived(incoming);
    } catch (e) {
      debugPrint('[OtpAutoFillManager] onCodeReceived callback error: $e');
    }
  }

  Future<void> _stopListening() async {
    // unregister listener but avoid setState if we're not mounted
    try {
      await SmsAutoFill().unregisterListener();
      cancel(); // CodeAutoFill.cancel
    } catch (e) {
      debugPrint('[OtpAutoFillManager] unregisterListener error: $e');
    }
    if (!mounted) return;
    if (_disposed) return;
    setState(() => _listening = false);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    // ensure listener is unregistered; don't await here to avoid dispose blocking
    SmsAutoFill().unregisterListener().catchError((e) {
      debugPrint('[OtpAutoFillManager] unregister on dispose error: $e');
    });
    cancel(); // CodeAutoFill.cancel
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // invisible manager — no UI
    return const SizedBox.shrink();
  }
}
