import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../viewmodels/profile_viewmodel.dart';
import '../../services/markets_service.dart';
import '../../services/api_service.dart' show ApiException;
import '../../services/balance_notifier.dart';
import '../../viewmodels/trade_viewmodel.dart';
import '../../models/prediction_market_model.dart';
import '../market_detail/widgets/trade_bottom_sheet.dart';

class OpenPositionsScreen extends StatefulWidget {
  const OpenPositionsScreen({super.key});

  @override
  State<OpenPositionsScreen> createState() => _OpenPositionsScreenState();
}

class _OpenPositionsScreenState extends State<OpenPositionsScreen> {
  bool _hasRefreshed = false;

  @override
  void initState() {
    super.initState();
    // Refresh positions when screen is first opened
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_hasRefreshed) {
        final viewModel = Provider.of<ProfileViewModel>(context, listen: false);
        viewModel.refreshPositions();
        _hasRefreshed = true;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh positions when screen becomes visible again (e.g., after returning from trade)
    // Only refresh if we've already initialized to avoid double refresh on first load
    if (mounted && _hasRefreshed) {
      final viewModel = Provider.of<ProfileViewModel>(context, listen: false);
      viewModel.refreshPositions();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Open Positions',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Consumer<ProfileViewModel>(
          builder: (context, viewModel, child) {
            if (viewModel.openPositions.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 64,
                      color: Colors.grey[600],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No open positions',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  const Text(
                    'Open positions',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Open Positions List
                  ...viewModel.openPositions.asMap().entries.map((entry) => 
                    _buildPositionItem(context, entry.value, entry.key)
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPositionItem(BuildContext context, ClosedPositionModel position, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131313),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: position.iconPath.isEmpty 
                  ? Colors.yellow 
                  : Colors.transparent,
            ),
            child: position.iconPath.isEmpty
                ? const Center(
                    child: Icon(Icons.image, size: 20, color: Colors.black),
                  )
                : position.iconPath.startsWith('http') || position.iconPath.startsWith('https')
                    ? ClipOval(
                        child: Image.network(
                          position.iconPath,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            color: Colors.yellow,
                            child: const Icon(Icons.image, size: 20, color: Colors.black),
                          ),
                        ),
                      )
                    : ClipOval(
                        child: Image.asset(
                          position.iconPath,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            color: Colors.yellow,
                            child: const Icon(Icons.image, size: 20, color: Colors.black),
                          ),
                        ),
                      ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  position.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  position.price,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                position.value,
                style: TextStyle(
                  color: position.isProfit ? const Color(0xFF34C759) : const Color(0xFFE92F2F),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  Icon(
                    position.isProfit ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                    color: position.isProfit ? const Color(0xFF34C759) : const Color(0xFFE92F2F),
                    size: 20,
                  ),
                  Text(
                    position.change,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => _sellPosition(context, position),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE92F2F),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Sell',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _sellPosition(BuildContext context, ClosedPositionModel position) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Fetch market details
      final marketsService = MarketsService();
      final market = await marketsService.getMarketDetails(position.marketId);

      // Close loading dialog
      if (context.mounted) {
        Navigator.pop(context);
      }

      // Create synthetic outcome if needed
      MarketOutcome outcome;
      if (market.outcomes.isNotEmpty) {
        outcome = market.outcomes.first;
      } else {
        // Default to Yes outcome for selling
        outcome = MarketOutcome(
          title: 'Yes',
          volume: market.volume,
          yesPrice: market.yesPrice,
        );
      }

      // Parse position value to get max sell amount
      // Remove $ sign and parse to double
      final valueString = position.value.replaceAll(RegExp(r'[^\d.]'), '');
      final maxSellAmount = double.tryParse(valueString) ?? 0.0;

      // Open trade bottom sheet with sell mode
      if (context.mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => ChangeNotifierProvider(
            create: (_) {
              final viewModel = TradeViewModel(
                market: market,
                outcome: outcome,
                isYes: true, // Default to Yes, user can change in the sheet
                balanceNotifier: Provider.of<BalanceNotifier>(context, listen: false),
                maxSellAmount: maxSellAmount, // Limit to position value
              );
              // Set order side to sell
              viewModel.setOrderSide(OrderSide.sell);
              return viewModel;
            },
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: const TradeBottomSheet(),
            ),
          ),
        ).then((_) {
          // Refresh positions after selling
          if (context.mounted) {
            final profileViewModel = Provider.of<ProfileViewModel>(context, listen: false);
            profileViewModel.refreshPositions();
          }
        });
      }
    } catch (e) {
      // Close loading dialog if still open
      if (context.mounted) {
        Navigator.pop(context);
      }

      // Show error message
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load market: ${e is ApiException ? e.message : e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

