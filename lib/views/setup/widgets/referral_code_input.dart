import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../models/referral_model.dart';
import '../../../viewmodels/setup_viewmodel.dart';

class ReferralCodeInput extends StatefulWidget {
  final Function(String code) onCodeSubmitted;
  final VoidCallback? onSkip;

  const ReferralCodeInput({
    super.key,
    required this.onCodeSubmitted,
    this.onSkip,
  });

  @override
  State<ReferralCodeInput> createState() => _ReferralCodeInputState();
}

class _ReferralCodeInputState extends State<ReferralCodeInput> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;
  ReferralCodeInfo? _codeInfo;
  bool _isValidating = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onCodeChanged(String value) {
    _debounce?.cancel();
    setState(() {
      _error = null;
      _codeInfo = null;
    });
    if (value.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 600), () => _validateCode(value));
  }

  Future<void> _validateCode(String code) async {
    if (code.isEmpty) return;
    setState(() {
      _isValidating = true;
      _error = null;
    });
    try {
      final viewModel = Provider.of<SetupViewModel>(context, listen: false);
      final info = await viewModel.validateReferralCode(code);
      if (!mounted) return;
      if (info != null && info.valid) {
        setState(() {
          _codeInfo = info;
          _isValidating = false;
        });
      } else {
        setState(() {
          _error = 'Invalid or expired code';
          _isValidating = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to validate code';
        _isValidating = false;
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      _controller.text = text;
      _onCodeChanged(text);
    }
  }

  Widget? _buildSuffixIcon() {
    if (_isValidating) {
      return const Padding(
        padding: EdgeInsets.only(right: 16),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      );
    }
    if (_codeInfo != null && _codeInfo!.valid) {
      return const Padding(
        padding: EdgeInsets.only(right: 16),
        child: Icon(Icons.check_circle, color: Color(0xFF4ADE80), size: 24),
      );
    }
    if (_error != null) {
      return const Padding(
        padding: EdgeInsets.only(right: 16),
        child: Icon(Icons.cancel, color: Color(0xFFF87171), size: 24),
      );
    }
    return null;
  }

  Color _getBorderColor() {
    if (_codeInfo != null && _codeInfo!.valid) return const Color(0xFF4ADE80);
    if (_error != null) return const Color(0xFFF87171);
    return const Color(0x33FFFFFF);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Input field: large, dark, rounded, thin border
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _getBorderColor(), width: 1),
          ),
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            onChanged: _onCodeChanged,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
            ),
            decoration: InputDecoration(
              hintText: 'Enter code',
              hintStyle: const TextStyle(
                color: Color(0xFF999999),
                fontSize: 17,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              suffixIcon: _buildSuffixIcon(),
              suffixIconConstraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            ),
          ),
        ),
        if (_codeInfo != null && _codeInfo!.valid) ...[
          const SizedBox(height: 8),
          Text(
            'Referral code is valid',
            style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: const TextStyle(color: Color(0xFFF87171), fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 20),
        // "I don't have a code" link
        Center(
          child: GestureDetector(
            onTap: widget.onSkip,
            child: Text(
              "I don't have a code",
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        // "Paste from clipboard" button – dark grey, rounded, white text
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _pasteFromClipboard,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2C2C2E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Paste from clipboard',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
            ),
          ),
        ),
        // When code is valid, show "Apply code" primary button
        if (_codeInfo != null && _codeInfo!.valid) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => widget.onCodeSubmitted(_controller.text),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryButton,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Apply code',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
