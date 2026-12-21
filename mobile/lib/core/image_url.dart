/// The backend builds some product image URLs from `req.protocol`, which can be
/// `http://` behind a TLS-terminating proxy. Android (release) and iOS (ATS)
/// block cleartext, so upgrade non-local http URLs to https.
String normalizeImageUrl(String url) {
  if (url.startsWith('http://')) {
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? '';
    final isLocal = host == 'localhost' ||
        host == '10.0.2.2' ||
        host.startsWith('192.168.') ||
        host == '127.0.0.1';
    if (!isLocal) return url.replaceFirst('http://', 'https://');
  }
  return url;
}
