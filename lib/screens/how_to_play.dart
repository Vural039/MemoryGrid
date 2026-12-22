import 'package:flutter/material.dart';
import '../widgets/glass_card.dart';

class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF221E2E), // Retro Charcoal
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Nasıl Oynanır?',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: Stack(
        children: [
          // Background decoration glows
          Positioned(
            top: -50,
            right: -50,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                    blurRadius: 100,
                    spreadRadius: 5,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.08),
                    blurRadius: 100,
                    spreadRadius: 5,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GlassCard(
                        padding: const EdgeInsets.all(24.0),
                        borderRadius: BorderRadius.circular(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.psychology_rounded, color: Color(0xFFF59E0B), size: 28),
                                SizedBox(width: 12),
                                Text(
                                  'Oyun Kuralları',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            _buildRuleStep(
                              context,
                              '1',
                              'Deseni Ezberle',
                              'Oyun başladığında grid üzerinde renkli ve farklı şekillerden oluşan bir desen belirecektir. Süre bitmeden bu deseni aklında tutmaya çalış.',
                              Icons.visibility_rounded,
                            ),
                            _buildRuleStep(
                              context,
                              '2',
                              'Blokları Sıraya Al',
                              'Desen gizlendikten sonra envanterindeki bloklara tıklayarak onları sol taraftaki yerleştirme sırasına (Queue) ekle.',
                              Icons.playlist_add_rounded,
                            ),
                            _buildRuleStep(
                              context,
                              '3',
                              'Hücrelere Yerleştir',
                              'Griddeki boş hücrelere tıklayarak sıradaki ilk bloğu o hücreye yerleştir. Doğru yerleşimler puan kazandırır.',
                              Icons.grid_view_rounded,
                            ),
                            _buildRuleStep(
                              context,
                              '4',
                              'Kombolarla Puanı Katla',
                              'Hata yapmadan yerleştirmeye devam ettikçe kombo kazanırsın. Her kombo kazandığın puanı 1.2x katlar, en fazla 5x!',
                              Icons.bolt_rounded,
                            ),
                            _buildRuleStep(
                              context,
                              '5',
                              'Sahte Bloklara Dikkat!',
                              'Envanterde desende bulunmayan aldatıcı sahte renkler belirecektir.',
                              Icons.warning_amber_rounded,
                            ),
                            _buildRuleStep(
                              context,
                              '6',
                              'Takılırsan İpucu Kullan',
                              'Sağ üstteki ampul, sıradaki ilk bloğun yerini kısa süre gösterir. Her oyunda 2 hakkın var. İpucuyla bulunan yer puan ve kombo kazandırmaz.',
                              Icons.lightbulb_rounded,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF9EAA),
                          foregroundColor: const Color(0xFF221E2E),
                          padding: const EdgeInsets.symmetric(horizontal: 40.0, vertical: 16.0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          elevation: 4,
                          shadowColor: const Color(0xFFFF9EAA).withValues(alpha: 0.5),
                        ),
                        child: const Text(
                          'Anladım',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleStep(
    BuildContext context,
    String number,
    String title,
    String description,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step number badge
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0xFF1E293B),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Color(0xFFF59E0B),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: Colors.white70, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
