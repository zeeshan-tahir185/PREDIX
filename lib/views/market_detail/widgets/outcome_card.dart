import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../models/prediction_market_model.dart';
import '../../../../viewmodels/market_detail_viewmodel.dart';
import '../../../../viewmodels/trade_viewmodel.dart';
import '../../../../services/balance_notifier.dart';
import 'trade_bottom_sheet.dart';

class OutcomeCard extends StatelessWidget {
  final MarketOutcome outcome;

  const OutcomeCard({super.key, required this.outcome});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131313),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outcome.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppConstants.formatVolume(outcome.volume)} Vol',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${outcome.chance}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildButton(
                  context: context,
                  text: 'Yes',
                  price: outcome.yesPrice,
                  color: const Color(0x2B34C759),
                  textColor: const Color(0xFF34C759),
                  isYes: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildButton(
                  context: context,
                  text: 'No',
                  price: outcome.noPrice,
                  color: const Color(0x3DFA7070),
                  textColor: const Color(0xFFFA7070),
                  isYes: false,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildButton({
    required BuildContext context,
    required String text,
    required double price,
    required Color color,
    required Color textColor,
    required bool isYes,
  }) {
    // Convert price to cents (multiply by 100 and round)
    final priceInCents = (price * 100).round();
    
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () {
          // We need access to the parent market, but OutcomeCard only has outcome.
          // For now, we'll pass a dummy market or need to refactor to pass market down.
          // Assuming we can get it from Provider if MarketDetailViewModel exposes it.
          final market = Provider.of<MarketDetailViewModel>(context, listen: false).market;
          if (market == null) return;
          
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => ChangeNotifierProvider(
              create: (_) => TradeViewModel(
                market: market,
                outcome: outcome,
                isYes: isYes,
                balanceNotifier: Provider.of<BalanceNotifier>(context, listen: false),
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                ),
                child: const TradeBottomSheet(),
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Buy $text',
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${priceInCents}¢',
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
