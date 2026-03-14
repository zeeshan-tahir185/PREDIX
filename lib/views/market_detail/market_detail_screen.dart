import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../viewmodels/market_detail_viewmodel.dart';
import 'widgets/outcome_card.dart';
import 'widgets/about_section.dart';
import 'widgets/related_markets_section.dart';
import 'widgets/holders_section.dart';

class MarketDetailScreen extends StatelessWidget {
  const MarketDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios,
                    color: Colors.white,
                    size: 20,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),

                // Centered title
                Expanded(
                  child: Center(
                    child: Consumer<MarketDetailViewModel>(
                      builder: (context, viewModel, _) {
                        if (viewModel.market == null) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          viewModel.market!.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // Right spacer to balance back button
                const SizedBox(width: 48),
              ],
            ),
            Expanded(
              child: Consumer<MarketDetailViewModel>(
                builder: (context, viewModel, child) {
                  if (viewModel.market == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final market = viewModel.market!;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    // Volume (total volume – same value as About section)
                    Text(
                      '${AppConstants.formatVolume(market.totalVolume)} Vol',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Header with Image and Title
                    Row(
                      children: [
                        ClipOval(
                          child: Container(
                            width: 48,
                            height: 48,
                            color: Colors.grey[800],
                            child: market.imageUrl == null || market.imageUrl!.isEmpty
                                ? const Icon(
                                    Icons.image,
                                    color: Colors.grey,
                                    size: 24,
                                  )
                                : market.imageUrl!.startsWith('http') || market.imageUrl!.startsWith('https')
                                    ? Image.network(
                                        market.imageUrl!,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return Container(
                                            color: Colors.grey[800],
                                            child: const Icon(
                                              Icons.image,
                                              color: Colors.grey,
                                              size: 24,
                                            ),
                                          );
                                        },
                                      )
                                    : Image.asset(
                                        market.imageUrl!,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return Container(
                                            color: Colors.grey[800],
                                            child: const Icon(
                                              Icons.image,
                                              color: Colors.grey,
                                              size: 24,
                                            ),
                                          );
                                        },
                                      ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            market.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Outcome Section Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          market.outcomes.length > 2 ? 'Outcomes' : 'Outcome',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Text(
                          '%',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Outcomes List (exclude 0% outcomes)
                    ...market.outcomes
                        .where((outcome) => outcome.chance != 0)
                        .map((outcome) => OutcomeCard(outcome: outcome)),

                    const SizedBox(height: 24),

                    // About Section
                    AboutSection(market: market),
                    const SizedBox(height: 24),

                    // Related Markets Section
                    const RelatedMarketsSection(),
                    const SizedBox(height: 24),

                    // Holders/Tabs Section
                    const HoldersSection(),
                        const SizedBox(height: 40),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
