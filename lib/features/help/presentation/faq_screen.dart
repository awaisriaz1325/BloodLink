import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The official FAQ page, shown in an in-app WebView. Only https links to
/// the authority's own site are loaded; anything else is refused.
class FaqScreen extends ConsumerStatefulWidget {
  const FaqScreen({super.key});

  static final Uri url = Uri.parse('https://pbta.punjab.gov.pk/faqs');

  @override
  ConsumerState<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends ConsumerState<FaqScreen> {
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          final ok =
              uri != null &&
              uri.scheme == 'https' &&
              uri.host == FaqScreen.url.host;
          return ok ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
        onPageStarted: (_) => setState(() => _loading = true),
        onPageFinished: (_) => setState(() => _loading = false),
        onWebResourceError: (_) => setState(() {
          _loading = false;
          _failed = true;
        }),
      ),
    )
    ..loadRequest(FaqScreen.url);

  bool _loading = true;
  bool _failed = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Official FAQ')),
    body: Stack(
      children: [
        if (_failed)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'The FAQ page could not load. Check your connection.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          WebViewWidget(controller: _controller),
        if (_loading && !_failed) const LinearProgressIndicator(),
      ],
    ),
  );
}
