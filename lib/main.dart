import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: InAppWebViewPage(),
    );
  }
}

class InAppWebViewPage extends StatefulWidget {
  const InAppWebViewPage({super.key});

  @override
  State<InAppWebViewPage> createState() => _InAppWebViewPageState();
}

class _InAppWebViewPageState extends State<InAppWebViewPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {

  InAppWebViewController? webViewController;
  late PullToRefreshController pullToRefreshController;

  bool isLoading = true;
  bool showBackButton = false;

  final String mainUrl = "https://toutici.ci/";

  late AnimationController _splashController;
  late Animation<double> _splashAnimation;

  DateTime? lastBackPressed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(
        color: const Color(0xFF007ACC),
        backgroundColor: Colors.white,
      ),
      onRefresh: () async {
        await webViewController?.reload();
      },
    );

    _splashController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _splashAnimation =
        Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(
        parent: _splashController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _splashController.dispose();
    super.dispose();
  }

  // 🔥 IMPORTANT : recharge après retour (Google login / App Link)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      webViewController?.reload();
    }
  }

  // 🔹 Bouton retour Android
  Future<bool> _onWillPop() async {
    if (webViewController != null) {
      bool canGoBack = await webViewController!.canGoBack();

      if (canGoBack) {
        webViewController!.goBack();
        return false;
      } else {
        if (lastBackPressed == null ||
            DateTime.now().difference(lastBackPressed!) >
                const Duration(seconds: 2)) {

          lastBackPressed = DateTime.now();

          if (!mounted) return false;

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Appuyez encore pour quitter")),
          );
          return false;
        } else {
          SystemNavigator.pop();
          return true;
        }
      }
    }
    return true;
  }

  void _onBackButtonPressed() async {
    if (webViewController != null) {
      bool canGoBack = await webViewController!.canGoBack();
      if (canGoBack) {
        webViewController!.goBack();
      } else {
        SystemNavigator.pop();
      }
    }
  }

  void _updateBackButtonVisibility(Uri? uri) {
    if (uri == null) return;

    String current = uri.toString().split('?')[0];
    String home = mainUrl.endsWith('/')
        ? mainUrl.substring(0, mainUrl.length - 1)
        : mainUrl;

    if (current.endsWith('/')) {
      current = current.substring(0, current.length - 1);
    }

    bool isHome = current == home;

    if (mounted) {
      setState(() {
        showBackButton = !isHome;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: Stack(
          children: [

            // 🔥 WEBVIEW
            InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(mainUrl)),

              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                thirdPartyCookiesEnabled: true,
                sharedCookiesEnabled: true,
                cacheEnabled: true,
                useShouldOverrideUrlLoading: true,
                mediaPlaybackRequiresUserGesture: false,
              ),

              pullToRefreshController: pullToRefreshController,

              onWebViewCreated: (controller) {
                webViewController = controller;
              },

              shouldOverrideUrlLoading: (controller, action) async {
                final uri = action.request.url;

                if (uri != null) {
                  String url = uri.toString();

                  // 🔥 GOOGLE → ouvrir Chrome sécurisé
                  if (url.contains("accounts.google.com")) {
                    await launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.inAppBrowserView,
                    );
                    return NavigationActionPolicy.CANCEL;
                  }

                  // 🔹 WhatsApp / tel / mail
                  if (url.contains("wa.me") ||
                      url.contains("whatsapp") ||
                      url.startsWith("tel:") ||
                      url.startsWith("mailto:")) {

                    await launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    );
                    return NavigationActionPolicy.CANCEL;
                  }

                  _updateBackButtonVisibility(uri);
                }

                return NavigationActionPolicy.ALLOW;
              },

              onLoadStart: (controller, url) {
                if (!mounted) return;

                setState(() {
                  isLoading = true;
                  _updateBackButtonVisibility(url);
                });
              },

              onLoadStop: (controller, url) {
                if (!mounted) return;

                pullToRefreshController.endRefreshing();

                setState(() {
                  isLoading = false;
                  _updateBackButtonVisibility(url);
                });
              },

              onReceivedError: (controller, request, error) {
                if (!mounted) return;

                setState(() {
                  isLoading = false;
                });
              },

              onPermissionRequest: (controller, request) async {
                return PermissionResponse(
                  resources: request.resources,
                  action: PermissionResponseAction.GRANT,
                );
              },
            ),

            // 🔹 Bouton retour
            if (showBackButton)
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Center(
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: Colors.white,
                    onPressed: _onBackButtonPressed,
                    child: const Icon(
                      Icons.arrow_back,
                      color: Color(0xFF007ACC),
                    ),
                  ),
                ),
              ),

            // 🔹 Loader
            if (isLoading)
              Container(
                color: Colors.white,
                child: Center(
                  child: ScaleTransition(
                    scale: _splashAnimation,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.shopping_cart,
                          color: Color(0xFF007ACC),
                          size: 100,
                        ),
                        SizedBox(height: 20),
                        Text(
                          "Toutici",
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF007ACC),
                          ),
                        ),
                        SizedBox(height: 20),
                        CircularProgressIndicator(
                          color: Color(0xFF007ACC),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}