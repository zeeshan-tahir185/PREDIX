import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../viewmodels/market_detail_viewmodel.dart';
import '../market_detail_screen.dart';

class RelatedMarketsSection extends StatelessWidget {
  const RelatedMarketsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<MarketDetailViewModel>(
      builder: (context, viewModel, child) {
        final filteredRelated = viewModel.relatedMarkets
            .where((m) => m.chance != 0)
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Related',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            // Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: viewModel.relatedFilters.map((filter) {
                  final isSelected = viewModel.selectedRelatedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildChip(context, filter, isSelected, viewModel),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            // List of Related Markets (exclude 0% chance)
            filteredRelated.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No related markets found',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredRelated.length,
                    itemBuilder: (context, index) {
                      final market = filteredRelated[index];
                      return GestureDetector(
                        onTap: () {
                          // Navigate to market detail
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChangeNotifierProvider(
                                create: (_) => MarketDetailViewModel.fromMarket(market: market),
                                child: const MarketDetailScreen(),
                              ),
                            ),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131313),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              ClipOval(
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  color: Colors.grey[800],
                                  child: market.imageUrl == null || market.imageUrl!.isEmpty
                                      ? const Icon(Icons.image, color: Colors.grey, size: 20)
                                      : market.imageUrl!.startsWith('http') || market.imageUrl!.startsWith('https')
                                          ? Image.network(
                                              market.imageUrl!,
                                              width: 40,
                                              height: 40,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) {
                                                return Container(
                                                  color: Colors.grey[800],
                                                  child: const Icon(Icons.image, color: Colors.grey, size: 20),
                                                );
                                              },
                                            )
                                          : Image.asset(
                                              market.imageUrl!,
                                              width: 40,
                                              height: 40,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) {
                                                return Container(
                                                  color: Colors.grey[800],
                                                  child: const Icon(Icons.image, color: Colors.grey, size: 20),
                                                );
                                              },
                                            ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      market.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${AppConstants.formatVolume(market.totalVolume)} Vol',
                                      style: TextStyle(
                                        color: Colors.grey[500],
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${market.chance}%',
                                style: const TextStyle(
                                  color: Color(0xFF34C759), // Green
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ],
        );
      },
    );
  }

  Widget _buildChip(BuildContext context, String label, bool isSelected, MarketDetailViewModel viewModel) {
    return GestureDetector(
      onTap: () => viewModel.setSelectedRelatedFilter(label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF007AFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.transparent : Colors.grey[900]!,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
