import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Sends the session cookie, also when Flutter runs on its own dev port.
http.Client createHttpClient() => BrowserClient()..withCredentials = true;
