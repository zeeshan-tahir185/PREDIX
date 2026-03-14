import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../viewmodels/trade_viewmodel.dart' show TradeViewModel, OrderType, OrderSide, ExpirationType;
import '../../../../viewmodels/profile_viewmodel.dart';
import '../../../../services/balance_notifier.dart';
import '../../widgets/custom_snackbar.dart';
import '../write_comment_screen.dart';

class TradeBottomSheet extends StatelessWidget {
  const TradeBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TradeViewModel>(
      builder: (context, viewModel, child) {
        // Initialize BalanceNotifier after build completes
        WidgetsBinding.instance.addPostFrameCallback((_) {
          viewModel.initializeBalanceNotifier(context);
        });
        
        return Consumer<BalanceNotifier>(
          builder: (context, balanceNotifier, child) {
            return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF121212), // Darker background for sheet
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: viewModel.primaryColor.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header (Order Type & Close)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Order Side Dropdown (Buy/Sell)
                  GestureDetector(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: Colors.transparent,
                        builder: (context) => Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF121212),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ListTile(
                                title: const Text('Buy', style: TextStyle(color: Colors.white)),
                                onTap: () {
                                  viewModel.setOrderSide(OrderSide.buy);
                                  Navigator.pop(context);
                                },
                                selected: viewModel.orderSide == OrderSide.buy,
                              ),
                              ListTile(
                                title: const Text('Sell', style: TextStyle(color: Colors.white)),
                                onTap: () {
                                  viewModel.setOrderSide(OrderSide.sell);
                                  Navigator.pop(context);
                                },
                                selected: viewModel.orderSide == OrderSide.sell,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131313),
                        border: Border.all(
                          width: 1,
                          color: Colors.grey.withOpacity(0.30),
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            viewModel.actionText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.keyboard_arrow_down, color: Colors.grey, size: 16),
                        ],
                      ),
                    ),
                  ),
                  
                  // Market/Limit Toggle
                  GestureDetector(
                    onTap: () {
                      viewModel.setOrderType(
                        viewModel.orderType == OrderType.market 
                            ? OrderType.limit 
                            : OrderType.market
                      );
                    },
                    child: Row(
                      children: [
                        Text(
                          viewModel.orderType == OrderType.market ? 'Market' : 'Limit',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.swap_vert, color: Colors.grey, size: 16),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              
              // Market Info
              Row(
                children: [
                  ClipOval(
                    child: Container(
                      width: 35,
                      height: 35,
                      color: Colors.grey[800],
                      child: viewModel.market.imageUrl == null || viewModel.market.imageUrl!.isEmpty
                          ? const Icon(
                              Icons.image,
                              color: Colors.grey,
                              size: 18,
                            )
                          : viewModel.market.imageUrl!.startsWith('http') || viewModel.market.imageUrl!.startsWith('https')
                              ? Image.network(
                                  viewModel.market.imageUrl!,
                                  width: 35,
                                  height: 35,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.grey[800],
                                      child: const Icon(
                                        Icons.image,
                                        color: Colors.grey,
                                        size: 18,
                                      ),
                                    );
                                  },
                                )
                              : Image.asset(
                                  viewModel.market.imageUrl!,
                                  width: 35,
                                  height: 35,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.grey[800],
                                      child: const Icon(
                                        Icons.image,
                                        color: Colors.grey,
                                        size: 18,
                                      ),
                                    );
                                  },
                                ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          viewModel.market.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 4,),
                        Row(
                          children: [
                            Text(
                              'Location', // Placeholder for subtitle
                              style: TextStyle(color: Colors.white, fontSize: 14,fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color:viewModel.isYes? Color(0xFF34C759).withValues(alpha: 0.17) :Color(0xFFB10E0E).withValues(alpha: 0.17),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    viewModel.outcomeText,
                                    style: TextStyle(
                                      color: viewModel.primaryColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.sync_alt,
                                    color: viewModel.primaryColor,
                                    size: 14
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Bal ${AppConstants.formatCompactCurrency(balanceNotifier.balance)}',
                          style: TextStyle(color: Colors.white.withOpacity(0.80), fontSize: 14,fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              
              // Content based on Order Type
              if (viewModel.orderType == OrderType.market)
                _buildMarketOrderView(context, viewModel)
              else
                _buildLimitOrderView(context, viewModel),

              const SizedBox(height: 16),

              // Comment box (for both popup and limit order)
              GestureDetector(
                onTap: () async {
                  final result = await Navigator.of(context).push<String?>(
                    MaterialPageRoute(
                      builder: (context) => WriteCommentScreen(
                        initialComment: viewModel.orderComment,
                      ),
                    ),
                  );
                  if (context.mounted && result != null) {
                    viewModel.setOrderComment(result);
                  } else if (context.mounted) {
                    viewModel.setOrderComment(null);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131313),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          viewModel.orderComment != null
                              ? (viewModel.orderComment!.length > 50
                                  ? '${viewModel.orderComment!.substring(0, 50)}...'
                                  : viewModel.orderComment!)
                              : 'I think that...',
                          style: TextStyle(
                            color: viewModel.orderComment != null
                                ? Colors.white
                                : Colors.grey[500],
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: Colors.grey[500],
                      ),
                    ],
                  ),
                ),
              ),
                
              const SizedBox(height: 24),
              
              // Error Message
              if (viewModel.error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.red, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              viewModel.error!,
                              style: const TextStyle(color: Colors.red, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                      // Retry button for server errors (502, 503, 504)
                      if (viewModel.error!.toLowerCase().contains('temporarily unavailable') ||
                          viewModel.error!.toLowerCase().contains('service') ||
                          viewModel.error!.toLowerCase().contains('try again'))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Align(
                            alignment: Alignment.centerRight,
                              child: TextButton(
                              onPressed: viewModel.isSubmitting ? null : () async {
                                // Clear error and retry
                                viewModel.clearError();
                                final success = await viewModel.submitOrder();
                                if (success && context.mounted) {
                                  CustomSnackbar.show(
                                    context,
                                    message: 'Order ${viewModel.actionText.toLowerCase()} successfully!',
                                    type: SnackbarType.success,
                                  );
                                  try {
                                    final profileViewModel = Provider.of<ProfileViewModel>(context, listen: false);
                                    profileViewModel.loadOpenPositions();
                                    profileViewModel.loadProfile();
                                  } catch (e) {
                                    // ProfileViewModel might not be in context
                                  }
                                  // Return true to indicate successful trade
                                  Navigator.of(context).pop(true);
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Retry',
                                style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              
              // Action Button
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.withValues(alpha: 0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: viewModel.isSubmitting
                      ? null
                      : () async {
                          final success = await viewModel.submitOrder();
                          if (success) {
                            // Show success message
                            if (context.mounted) {
                              CustomSnackbar.show(
                                context,
                                message: 'Order ${viewModel.actionText.toLowerCase()} successfully!',
                                type: SnackbarType.success,
                              );
                              
                              // Refresh positions if ProfileViewModel is available
                              try {
                                final profileViewModel = Provider.of<ProfileViewModel>(context, listen: false);
                                // Refresh open positions specifically (since we're selling)
                                // This ensures the sold position is removed from the list
                                profileViewModel.loadOpenPositions();
                                // Also refresh profile for chart data updates
                                profileViewModel.loadProfile();
                              } catch (e) {
                                // ProfileViewModel might not be in context, that's okay
                              }
                              
                              // Close bottom sheet and return true to indicate successful trade
                              Navigator.of(context).pop(true);
                            }
                          } else if (viewModel.error != null && context.mounted) {
                            // Show error snackbar for better visibility (especially for 502 errors)
                            CustomSnackbar.show(
                              context,
                              message: viewModel.error!,
                              type: SnackbarType.error,
                            );
                          }
                          // Error is also shown inline via viewModel.error
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: viewModel.isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          '${viewModel.actionText} ${viewModel.outcomeText}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'By trading, you agree to the Terms of Use.',
                  style: TextStyle(color: Colors.grey, fontSize: 10),
                ),
              ),
              const SizedBox(height: 20), // Bottom padding
            ],
          ),
        );
          },
        );
      },
    );
  }

  Widget _buildMarketOrderView(BuildContext context, TradeViewModel viewModel) {
    final isSell = viewModel.orderSide == OrderSide.sell;
    final hasPrePopulatedShares = isSell && viewModel.shares > 0;
    
    return Column(
      children: [
        // Show pre-populated shares info when selling with shares
        if (hasPrePopulatedShares)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.blue, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Selling ${viewModel.shares.toStringAsFixed(4)} shares',
                    style: const TextStyle(color: Colors.blue, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        
        // Amount Input Row (only show if not using pre-populated shares for sell)
        if (!hasPrePopulatedShares || !isSell)
          Row(
            children: [
              // Decrease Button
              _buildCircleButton(
                icon: Icons.remove,
                onTap: () => viewModel.updateAmount((viewModel.amount - 1).clamp(0, viewModel.maxAmount)),
              ),

              // Amount Input Field with Dollar Sign
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline, // Align to baseline
                  textBaseline: TextBaseline.alphabetic, // Use alphabetic baseline
                  children: [
                    const Text(
                      '\$',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.w500,
                        height: 1.0, // Match line height
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      flex: 1,
                      child: SizedBox(
                        width: 50,
                        child: TextField(
                          controller: viewModel.amountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: false),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.w500,
                            height: 1.0, // Match line height
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: '0',
                            hintStyle: TextStyle(
                              color: Colors.grey,
                              fontSize: 48,
                              fontWeight: FontWeight.w500,
                              height: 1.0,
                            ),
                            contentPadding: EdgeInsets.zero,
                            isDense: true,
                          ),
                          onChanged: (value) {
                            viewModel.setAmountFromText(value);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Increase Button
              _buildCircleButton(
                icon: Icons.add,
                onTap: () => viewModel.addToAmount(1),
              ),
            ],
          ),
        
        // To Win and Avg Price Display (only for buy market orders)
        if (viewModel.amount > 0 && 
            viewModel.orderSide == OrderSide.buy && 
            viewModel.orderType == OrderType.market) ...[
          const SizedBox(height: 16),
    Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
    color: const Color(0xFF34C759).withValues(alpha: 0.17),
    borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
    const Text(
    'To win ',
    style: TextStyle(
    color: Color(0xFF34C759),
    fontSize: 16,
    fontWeight: FontWeight.bold,
    ),
    ),
    Text(
    '\$${viewModel.toWinAmount.toStringAsFixed(2)}',
    style: const TextStyle(
    color: Color(0xFF34C759),
    fontSize: 16,
    fontWeight: FontWeight.bold,
    ),
    ),
    ],
    ),
    ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Avg Price ${viewModel.avgPriceInCents.toStringAsFixed(1)}¢',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        
        // Show "Sell All" option for sell orders
        if (isSell && !hasPrePopulatedShares)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: GestureDetector(
              onTap: () {
                // Clear both amount and shares to sell all
                viewModel.setAmount(0);
                viewModel.updateShares(0);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.sell, color: Colors.blue, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Sell All Shares',
                      style: TextStyle(
                        color: Colors.blue,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        
        // Quick Add Buttons (only for buy orders or sell orders without pre-populated shares)
        if (!isSell || !hasPrePopulatedShares) ...[
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildQuickAddButton(viewModel, 1, label: '+\$1'),
              _buildQuickAddButton(viewModel, 20, label: '+\$20'),
              _buildQuickAddButton(viewModel, 100, label: '+\$100'),
              _buildQuickAddButton(viewModel, 0, label: 'Max', isMax: true),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCircleButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF131313),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }

  Widget _buildQuickAddButton(TradeViewModel viewModel, double amount, {required String label, bool isMax = false}) {
    return GestureDetector(
      onTap: () => isMax ? viewModel.setMaxAmount() : viewModel.addToAmount(amount),
      child: Container(
        width: 70,
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF131313),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildLimitOrderView(BuildContext context, TradeViewModel viewModel) {
    return Column(
      children: [
        // Limit Price Input
        _buildInputRow(
          label: 'Limit Price',
          value: '${viewModel.limitPrice.toInt()}¢',
          onDecrease: viewModel.decrementLimitPrice,
          onIncrease: viewModel.incrementLimitPrice,
        ),
        const SizedBox(height: 12),
        
        // Shares Input
        _buildInputRow(
          label: 'Shares',
          value: '${viewModel.shares}',
          onDecrease: () => viewModel.updateShares((viewModel.shares - 1).clamp(0, 99999)),
          onIncrease: () => viewModel.updateShares(viewModel.shares + 1),
        ),
        const SizedBox(height: 12),
        
        // Quick Share Adjustments
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
             _buildSmallButton('-100', () => viewModel.updateShares((viewModel.shares - 100).clamp(0, 99999))),
             const SizedBox(width: 8),
             _buildSmallButton('-10', () => viewModel.updateShares((viewModel.shares - 10).clamp(0, 99999))),
             const SizedBox(width: 8),
             _buildSmallButton('+10', () => viewModel.updateShares(viewModel.shares + 10)),
             const SizedBox(width: 8),
             _buildSmallButton('+100', () => viewModel.updateShares(viewModel.shares + 100)),
          ],
        ),
        const SizedBox(height: 20),
        
        // Expiration Toggle
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10,vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Set Expiration', style: TextStyle(color: Colors.white,fontSize:15,fontWeight: FontWeight.w600)),

              Transform.scale(
                scale: 0.8,
                child: CupertinoSwitch(
                  value: viewModel.expirationEnabled,
                  thumbIcon: WidgetStateProperty.resolveWith<Icon?>((Set<WidgetState> states) {
                    if (states.contains(WidgetState.disabled)) {
                      return const Icon(Icons.close);
                    }
                    return null;
                  }),
                  inactiveThumbColor: Colors.white,
                  trackColor: Color(0xFF2B2B2B),
                  activeColor: Color(0xFF2B2B2B),
                  thumbColor: Colors.blue,
                  onChanged: viewModel.toggleExpiration,
                ),
              ),
            ],
          ),
        ),
        
        if (viewModel.expirationEnabled) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => viewModel.setExpirationType(ExpirationType.untilCancelled),
                  child: _buildSelectableButton(
                    'Until cancelled', 
                    viewModel.expirationType == ExpirationType.untilCancelled
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => viewModel.setExpirationType(ExpirationType.endOfDay),
                  child: _buildSelectableButton(
                    'End of day', 
                    viewModel.expirationType == ExpirationType.endOfDay
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showDatePicker(context, viewModel),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: viewModel.expirationType == ExpirationType.custom ? const Color(0xFF2C2C2E) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        width: viewModel.expirationType == ExpirationType.custom ? 1.2 : 1,
                        color: viewModel.expirationType == ExpirationType.custom 
                            ? Colors.white.withValues(alpha: 0.3) 
                            : Colors.grey.withValues(alpha: 0.3),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      viewModel.expirationType == ExpirationType.custom && viewModel.expirationDate != null
                          ? '${viewModel.expirationDate!.day}/${viewModel.expirationDate!.month}' 
                          : 'Custom',
                      style: TextStyle(
                        color: viewModel.expirationType == ExpirationType.custom ? Colors.white : Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
        
        const SizedBox(height: 20),
        
        // Summary
        _buildSummaryRow('Total', '\$${(viewModel.limitPrice * viewModel.shares / 100).toStringAsFixed(2)}', Colors.blue),
        Padding(padding: EdgeInsets.symmetric(horizontal: 18),child: Divider(color: Colors.grey.withOpacity(0.30),)),
        _buildSummaryRow('To Win', '\$${((100 - viewModel.limitPrice) * viewModel.shares / 100).toStringAsFixed(2)}', const Color(0xFF4ADE80)),
      ],
    );
  }

  Widget _buildInputRow({
    required String label,
    required String value,
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Flexible(
            flex: 3,
            child: SizedBox(child:
            Row(
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Spacer(),
                IconButton(
                  icon: const Icon(Icons.remove, color: Colors.grey, size: 20),
                  onPressed: onDecrease,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            )),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
                value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ),

          const SizedBox(width: 16),
          Flexible(
            flex: 0,
            child: IconButton(
              icon: const Icon(Icons.add, color: Colors.grey, size: 20),
              onPressed: onIncrease,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallButton(String text, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(
            width: 1,
            color: Colors.grey.withOpacity(0.30)
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style:  TextStyle(color: Colors.white, fontSize: 14,fontWeight:FontWeight.w600 ),
        ),
      ),
    );
  }

  Widget _buildSelectableButton(String text, bool isSelected) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? Colors.transparent : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          width: isSelected ? 1.2 : 1,
          color: isSelected ? Colors.white.withValues(alpha:0.3) : Colors.grey.withValues(alpha: 0.3),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          color: isSelected ? Colors.white : Colors.grey,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white)),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  void _showDatePicker(BuildContext context, TradeViewModel viewModel) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          height: 400,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Select Date',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Theme(
                  data: ThemeData.dark().copyWith(
                    colorScheme: const ColorScheme.dark(
                      primary: Colors.blue,
                      onPrimary: Colors.white,
                      surface: Color(0xFF121212),
                      onSurface: Colors.white,
                    ),
                  ),
                  child: CalendarDatePicker(
                    initialDate: viewModel.expirationDate ?? DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                    onDateChanged: (date) {
                      viewModel.setExpirationDate(date);
                      Navigator.pop(context);
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
