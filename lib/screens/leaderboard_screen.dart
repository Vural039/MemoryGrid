import 'package:flutter/material.dart';

import '../core/leaderboard_entry.dart';
import '../systems/game_api.dart';

/// Best scores of this week and of all time.
class LeaderboardScreen extends StatelessWidget {
  final GameApi gameApi;

  const LeaderboardScreen({super.key, required this.gameApi});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF221E2E),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Sıralama',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          bottom: const TabBar(
            labelColor: Color(0xFFFF9EAA),
            unselectedLabelColor: Colors.white60,
            indicatorColor: Color(0xFFFF9EAA),
            dividerColor: Colors.white12,
            tabs: [Tab(text: 'Bu Hafta'), Tab(text: 'Tüm Zamanlar')],
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: TabBarView(
                children: [
                  _LeaderboardTab(gameApi: gameApi, weekly: true),
                  _LeaderboardTab(gameApi: gameApi, weekly: false),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeaderboardTab extends StatefulWidget {
  final GameApi gameApi;
  final bool weekly;

  const _LeaderboardTab({required this.gameApi, required this.weekly});

  @override
  State<_LeaderboardTab> createState() => _LeaderboardTabState();
}

class _LeaderboardTabState extends State<_LeaderboardTab>
    with AutomaticKeepAliveClientMixin {
  /// Null until loaded for the first time.
  List<LeaderboardEntry>? _entries;
  bool _hasFailed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entries = await widget.gameApi.fetchLeaderboard(weekly: widget.weekly);
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _hasFailed = false;
      });
    } catch (error) {
      debugPrint('Loading the leaderboard failed: $error');
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  void _retry() {
    setState(() => _hasFailed = false);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final entries = _entries;

    if (_hasFailed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Sıralama yüklenemedi. İnternetini kontrol edip tekrar dene.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _retry,
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white70),
                child: const Text('TEKRAR DENE'),
              ),
            ],
          ),
        ),
      );
    }
    if (entries == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF9EAA)),
      );
    }

    final myEntry = entries.where((entry) => entry.isMe).firstOrNull;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: entries.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
                    children: [
                      Text(
                        widget.weekly
                            ? 'Bu hafta henüz skor yok. İlk sen ol!'
                            : 'Henüz skor yok. İlk sen ol!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: entries.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _LeaderboardRow(entry: entries[index]),
                    ),
                  ),
          ),
        ),
        // The player's own place stays visible below the list
        if (entries.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: Text(
              myEntry == null
                  ? 'Listede henüz skorun yok'
                  : 'Senin sıran: ${myEntry.place}  •  ${myEntry.score} puan',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  static const Color _accent = Color(0xFFFF9EAA);

  final LeaderboardEntry entry;

  const _LeaderboardRow({required this.entry});

  Color get _placeColor => switch (entry.place) {
        1 => const Color(0xFFFFD700), // Gold
        2 => const Color(0xFFC0C0C0), // Silver
        3 => const Color(0xFFCD7F32), // Bronze
        _ => Colors.white60,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: entry.isMe
            ? _accent.withValues(alpha: 0.15)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: entry.isMe ? _accent.withValues(alpha: 0.5) : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${entry.place}',
                style: TextStyle(
                  color: _placeColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Seviye ${entry.level}',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${entry.score}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
