import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/prediction_market_model.dart';

class PredictionCard extends StatelessWidget {
  final PredictionMarket market;
  final VoidCallback? onTap;
  final VoidCallback? onYesTap;
  final VoidCallback? onNoTap;
  final void Function(int outcomeIndex, bool isYes)? onOutcomeTap;
  final void Function(int outcomeIndex)? onMatchOutcomeTap;

  const PredictionCard({
    super.key,
    required this.market,
    this.onTap,
    this.onYesTap,
    this.onNoTap,
    this.onOutcomeTap,
    this.onMatchOutcomeTap,
  });

  static bool isMatchStyle(PredictionMarket market) {
    if (market.outcomes.length < 2 || market.outcomes.length > 3) return false;
    return market.category.toLowerCase().contains('sport');
  }

  bool get _isMultiOption => PredictionCard.isMultiOption(market);

  static bool isMultiOption(PredictionMarket market) {
    if (isMatchStyle(market)) return false;
    if (market.outcomes.length < 2) return false;
    if (market.outcomes.length == 2) {
      final a = market.outcomes[0].title.trim().toLowerCase();
      final b = market.outcomes[1].title.trim().toLowerCase();
      if ((a == 'yes' && b == 'no') || (a == 'no' && b == 'yes')) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF131313),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(width: 1, color: const Color(0xFF282828)),
        ),
        child: PredictionCard.isMatchStyle(market)
            ? _buildMatchCard(context)
            : (_isMultiOption ? _buildMultiOptionCard(context) : _buildBinaryCard(context)),
      ),
    );
  }

  Widget _buildMatchCard(BuildContext context) {
    final outcomes = market.outcomes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < outcomes.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildMatchRow(outcomes[i]),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildMatchOutcomeButton(
                outcomes[0].title,
                backgroundColor: _matchButtonBg(0, 3),
                textColor: _matchButtonTextColor(0, 3),
                onTap: () => onMatchOutcomeTap?.call(0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMatchOutcomeButton(
                'Draw',
                backgroundColor: _matchButtonBg(1, 3),
                textColor: _matchButtonTextColor(1, 3),
                onTap: () => onMatchOutcomeTap?.call(outcomes.length >= 3 ? 1 : -1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMatchOutcomeButton(
                outcomes.length >= 3 ? outcomes[2].title : outcomes[1].title,
                backgroundColor: _matchButtonBg(2, 3),
                textColor: _matchButtonTextColor(2, 3),
                onTap: () => onMatchOutcomeTap?.call(outcomes.length >= 3 ? 2 : 1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMatchRow(MarketOutcome outcome) {
    return Row(
      children: [
        ClipOval(
          child: Container(
            width: 40,
            height: 40,
            color: Colors.grey[800],
            child: Center(
              child: Text(
                outcome.title.isNotEmpty ? outcome.title[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          '0',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            outcome.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          '${outcome.chance}%',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  static Color _matchButtonBg(int index, int total) {
    if (index == 0) return const Color(0x2BEE6F6F);
    if (index == 1) return const Color(0x2B878B88);
    return const Color(0xFF3C3019);
  }

  static Color _matchButtonTextColor(int index, int total) {
    if (index == 0) return const Color(0xFFC73434);
    if (index == 1) return const Color(0xFF565B57);
    return const Color(0xFFFCAF17);
  }

  Widget _buildMatchOutcomeButton(
    String text, {
    required Color backgroundColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFamily: AppConstants.fontFamily,
              letterSpacing: -0.24,
              height: 1.0,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _buildBinaryCard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIcon(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                market.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: _CircularProgressPercent(value: market.yesPrice),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildButton(
                text: 'Yes',
                color: const Color(0x2B34C759),
                textColor: const Color(0xFF239F40),
                onTap: onYesTap ?? () {},
                height: 44,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildButton(
                text: 'No',
                color: const Color(0x2BEE6F6F),
                textColor: const Color(0xFFC73434),
                onTap: onNoTap ?? () {},
                height: 44,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMultiOptionCard(BuildContext context) {
    final outcomes = market.outcomes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIcon(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                market.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (int i = 0; i < outcomes.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildOptionRow(context, outcomes[i], i),
        ],
      ],
    );
  }

  Widget _buildIcon() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 48,
        height: 48,
        color: Colors.grey[800],
        child: market.imageUrl == null || market.imageUrl!.isEmpty
            ? const Icon(Icons.flag, color: Colors.grey, size: 24)
            : market.imageUrl!.startsWith('http') || market.imageUrl!.startsWith('https')
                ? Image.network(
                    market.imageUrl!,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.flag, color: Colors.grey, size: 24),
                  )
                : Image.asset(
                    market.imageUrl!,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.flag, color: Colors.grey, size: 24),
                  ),
      ),
    );
  }

  Widget _buildOptionRow(BuildContext context, MarketOutcome outcome, int index) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            outcome.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            '${outcome.chance}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _buildSmallButton(
          text: 'Yes',
          color: const Color(0x2B34C759),
          textColor: const Color(0xFF239F40),
          onTap: () => onOutcomeTap?.call(index, true),
        ),
        const SizedBox(width: 6),
        _buildSmallButton(
          text: 'No',
          color: const Color(0x2BEE6F6F),
          textColor: const Color(0xFFC73434),
          onTap: () => onOutcomeTap?.call(index, false),
        ),
      ],
    );
  }

  Widget _buildSmallButton({
    required String text,
    required Color color,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: AppConstants.fontFamily,
              letterSpacing: -0.24,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildButton({
    required String text,
    required Color color,
    required Color textColor,
    required VoidCallback onTap,
    double height = 44,
    double fontSize = 16,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: height,
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              fontFamily: AppConstants.fontFamily,
              letterSpacing: -0.24,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _CircularProgressPercent extends StatelessWidget {
  final double value;

  const _CircularProgressPercent({required this.value});

  @override
  Widget build(BuildContext context) {
    const width = 100.0;
    const height = 53.0;
    const strokeWidth = 6.0;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size(width, height),
            painter: _SemiCircleProgressPainter(
              value: value,
              fillColor: const Color(0xFF2380EA),
              backgroundColor: const Color(0xFF303030),
              strokeWidth: strokeWidth,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text(
              '${(value * 100).round()}%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SemiCircleProgressPainter extends CustomPainter {
  final double value;
  final Color fillColor;
  final Color backgroundColor;
  final double strokeWidth;

  _SemiCircleProgressPainter({
    required this.value,
    required this.fillColor,
    required this.backgroundColor,
    this.strokeWidth = 6.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final rect = Rect.fromLTWH(0, 0, side, side);

    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 3.14159, 3.14159, false, bgPaint);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final sweep = 3.14159 * value.clamp(0.0, 1.0);
    canvas.drawArc(rect, 3.14159, sweep, false, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _SemiCircleProgressPainter old) =>
      old.value != value ||
      old.fillColor != fillColor ||
      old.backgroundColor != backgroundColor ||
      old.strokeWidth != strokeWidth;
}
