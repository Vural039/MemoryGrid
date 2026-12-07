import 'package:flutter/material.dart';

import '../systems/feedback_api.dart';
import '../widgets/glass_card.dart';

/// A single message to the developer.
class FeedbackScreen extends StatefulWidget {
  final FeedbackApi feedbackApi;

  const FeedbackScreen({super.key, required this.feedbackApi});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const Color _accent = Color(0xFFFF9EAA);
  static const Color _background = Color(0xFF221E2E);

  final _controller = TextEditingController();
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _controller.text.trim();
    if (message.isEmpty) {
      setState(() => _error = 'Önce mesajını yaz.');
      return;
    }
    // The text field counts an emoji as one character, the database does not
    if (message.runes.length > FeedbackApi.maxLength) {
      setState(() => _error = 'Mesajın çok uzun, biraz kısalt.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _error = null;
    });
    final error = await widget.feedbackApi.send(message);
    if (!mounted) return;

    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mesajın gönderildi, teşekkürler!')),
      );
      Navigator.pop(context);
      return;
    }
    setState(() {
      _isBusy = false;
      _error = switch (error) {
        FeedbackError.limitReached =>
          'Bir günde en fazla 5 mesaj gönderebilirsin. Yarın tekrar dene.',
        FeedbackError.failed =>
          'Mesaj gönderilemedi. İnternetini kontrol edip tekrar dene.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Görüş Bildir',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: GlassCard(
                padding: const EdgeInsets.all(24.0),
                borderRadius: BorderRadius.circular(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _controller,
                      enabled: !_isBusy,
                      minLines: 5,
                      maxLines: 10,
                      maxLength: FeedbackApi.maxLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Bir hata mı buldun, önerin mi var?',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mesajınla birlikte kullanıcı adın, platformun ve uygulama sürümün gönderilir.',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: _accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isBusy ? null : _send,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: _background,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: _isBusy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'GÖNDER',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
