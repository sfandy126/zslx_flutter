import 'dart:async';

import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../network/md_post.dart';
import '../utils/totast.dart';

class MDCodeField extends StatefulWidget {
  const MDCodeField({
    required this.controller,
    required this.phone,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String phone;
  final ValueChanged<String> onChanged;

  @override
  State<MDCodeField> createState() => _MDCodeFieldState();
}

class _MDCodeFieldState extends State<MDCodeField> {
  Timer? _timer;
  int _countdown = 0;
  bool _isSending = false;
  bool _hasSentCode = false;

  bool get _canSendCode =>
      widget.phone.length == 11 && !_isSending && _countdown == 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonText = _countdown > 0
        ? '重新发送${_countdown}s'
        : _hasSentCode
        ? '重新获取'
        : '获取验证码';

    return TextField(
      controller: widget.controller,
      onChanged: widget.onChanged,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        hintText: '请输入验证码',
        suffixIcon: TextButton(
          onPressed: _canSendCode ? _sendCode : null,
          style: TextButton.styleFrom(
            overlayColor: AppColors.transparent,
            splashFactory: NoSplash.splashFactory,
          ),
          child: Text(
            buttonText,
            style: TextStyle(
              fontSize: 14,
              fontWeight: .w400,
              color: _canSendCode ? AppColors.theme : AppColors.grayAAA,
            ),
          ),
        ),
        filled: true,
        fillColor: AppColors.background,
        border: OutlineInputBorder(
          borderRadius: .circular(28),
          borderSide: .none,
        ),
      ),
    );
  }

  Future<void> _sendCode() async {
    if (widget.phone.length != 11) {
      MDTotast.error('请输入11位手机号');
      return;
    }

    setState(() => _isSending = true);
    final result = await MDPost.sendApiSession(
      cmd: .cmdSendCode,
      params: {'account': widget.phone, 'type': 'mobile'},
    );
    if (!mounted) return;

    setState(() => _isSending = false);
    if (!result.isSuccess) {
      MDTotast.error(result.msg ?? '验证码发送失败');
      return;
    }

    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() {
      _hasSentCode = true;
      _countdown = 60;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdown <= 1) {
        timer.cancel();
        setState(() => _countdown = 0);
        return;
      }
      setState(() => _countdown--);
    });
  }
}
