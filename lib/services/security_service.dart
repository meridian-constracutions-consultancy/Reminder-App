import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class UrlSecurityResult {
  final bool isSafe;
  final String statusLabel;
  final String reason;
  final Uri? normalizedUri;

  const UrlSecurityResult({
    required this.isSafe,
    required this.statusLabel,
    required this.reason,
    this.normalizedUri,
  });
}

/// Centralized application, API, website-link, and input security layer.
class SecurityService {
  SecurityService._();

  static final Random _secureRandom = Random.secure();

  static const int pbkdf2Iterations = 10000;

  static String generateSalt() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Generates a high-entropy 16-character Admin Master Recovery Key formatted
  /// as `MCR-XXXX-XXXX-XXXX-XXXX` using unambiguous uppercase characters.
  static String generateMasterKey() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String group() => List<String>.generate(
          4,
          (_) => alphabet[_secureRandom.nextInt(alphabet.length)],
        ).join();
    return 'MCR-${group()}-${group()}-${group()}-${group()}';
  }

  /// Key-stretched PBKDF2-HMAC-SHA256 digest (`pbkdf2_sha256$<iter>$<hex>`)
  /// compatible byte-for-byte with Node.js `crypto.pbkdf2Sync(..., 'sha256')`.
  static String hashPasscode(
    String passcode,
    String salt, {
    int iterations = pbkdf2Iterations,
  }) {
    final digest = _pbkdf2Sha256(
      utf8.encode(passcode.trim()),
      utf8.encode(salt),
      iterations,
      32,
    );
    return 'pbkdf2_sha256\$$iterations\$$digest';
  }

  static bool isPbkdf2Hash(String hash) =>
      hash.startsWith('pbkdf2_sha256\$');

  static String _pbkdf2Sha256(
    List<int> passwordBytes,
    List<int> saltBytes,
    int iterations,
    int keyLengthBytes,
  ) {
    final hmac = Hmac(sha256, passwordBytes);
    final result = BytesBuilder(copy: false);
    final blocks = (keyLengthBytes + 31) ~/ 32;

    for (int blockIndex = 1; blockIndex <= blocks; blockIndex++) {
      final initialInput = <int>[
        ...saltBytes,
        (blockIndex >> 24) & 0xff,
        (blockIndex >> 16) & 0xff,
        (blockIndex >> 8) & 0xff,
        blockIndex & 0xff,
      ];
      var u = hmac.convert(initialInput).bytes;
      final t = Uint8List.fromList(u);
      for (int iter = 2; iter <= iterations; iter++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      result.add(t);
    }

    final bytes = result.takeBytes().sublist(0, keyLengthBytes);
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Constant-time comparison verifying PBKDF2-HMAC-SHA256 hashes (and legacy
  /// single-round SHA-256 hashes so existing accounts upgrade seamlessly).
  static bool verifyPasscode(
    String passcode,
    String salt,
    String expectedHash,
  ) {
    String actual;
    if (expectedHash.startsWith('pbkdf2_sha256\$')) {
      final parts = expectedHash.split('\$');
      final iterations =
          parts.length == 3 ? (int.tryParse(parts[1]) ?? pbkdf2Iterations) : pbkdf2Iterations;
      actual = hashPasscode(passcode, salt, iterations: iterations);
    } else {
      final bytes = utf8.encode('$salt:${passcode.trim()}');
      actual = sha256.convert(bytes).toString();
    }

    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (int i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Strips null bytes, control chars, and HTML/script injection tags.
  static String sanitizeText(String input) {
    var cleaned = input
        .replaceAll('\u0000', '')
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
        .replaceAll(RegExp(r'<script[^>]*>.*?</script>', caseSensitive: false, dotAll: true), '')
        .replaceAll(RegExp(r'</?[a-zA-Z][^>]*>'), '');
    return cleaned.trim();
  }

  /// Masks sensitive API keys/tokens before displaying or logging.
  static String maskSecret(String secret) {
    final s = secret.trim();
    if (s.isEmpty) return '';
    if (s.length <= 8) return '••••••••';
    return '${s.substring(0, 4)}••••••••${s.substring(s.length - 4)}';
  }

  /// Strict API endpoint guard: HTTPS-only, no embedded credentials,
  /// no SSRF private/loopback/metadata IP ranges, and no URL query secrets.
  static UrlSecurityResult validateApiEndpoint(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked',
        reason: 'API endpoint URL cannot be empty.',
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Invalid URL',
        reason: 'Malformed API URL.',
      );
    }

    if (uri.scheme.toLowerCase() != 'https') {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked (Insecure)',
        reason: 'Only encrypted HTTPS API endpoints are permitted.',
      );
    }

    if (uri.userInfo.isNotEmpty) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked',
        reason: 'API URL must not contain embedded username/password credentials.',
      );
    }

    if (_isPrivateOrRestrictedHost(uri.host)) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked (SSRF Guard)',
        reason: 'Private, loopback, or cloud-metadata IP hosts are blocked.',
      );
    }

    final lowerQuery = uri.query.toLowerCase();
    if (lowerQuery.contains('apikey=') ||
        lowerQuery.contains('token=') ||
        lowerQuery.contains('secret=') ||
        lowerQuery.contains('password=')) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked',
        reason: 'API secrets must be sent in headers, never in URL query strings.',
      );
    }

    return UrlSecurityResult(
      isSafe: true,
      statusLabel: 'Verified HTTPS API',
      reason: 'Passes HTTPS, SSRF, and credential safety checks.',
      normalizedUri: uri,
    );
  }

  /// Website & external link security validator: blocks script/file/data URI
  /// schemes, embedded credentials, punycode spoofing, raw IP links, and HTTP.
  static UrlSecurityResult validateWebsiteUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Empty Link',
        reason: 'Enter a website URL to inspect.',
      );
    }

    if (trimmed.length > 2048) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked',
        reason: 'URL exceeds maximum safe length (2048 characters).',
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked',
        reason: 'Invalid URL format. Include https:// prefix.',
      );
    }

    final scheme = uri.scheme.toLowerCase();
    const dangerousSchemes = {
      'javascript',
      'data',
      'vbscript',
      'file',
      'intent',
      'ftp',
    };
    if (dangerousSchemes.contains(scheme) || (scheme != 'https' && scheme != 'http')) {
      return UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Dangerous Scheme Blocked',
        reason: 'Scheme "$scheme:" is blocked for security.',
      );
    }

    if (uri.host.isEmpty) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Blocked',
        reason: 'Website link has no valid domain host.',
      );
    }

    if (uri.userInfo.isNotEmpty) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Phishing Risk Blocked',
        reason: 'Links with embedded user:password@ credentials are blocked.',
      );
    }

    if (scheme == 'http') {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Unencrypted HTTP Warning',
        reason: 'Plain HTTP is insecure; use HTTPS to protect tender & login traffic.',
      );
    }

    final hostLower = uri.host.toLowerCase();
    if (hostLower.contains('xn--')) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Homograph Risk Blocked',
        reason: 'Punycode (xn--) internationalized domain flagged for spoofing protection.',
      );
    }

    if (_isPrivateOrRestrictedHost(hostLower) || _looksLikeRawIp(hostLower)) {
      return const UrlSecurityResult(
        isSafe: false,
        statusLabel: 'Suspicious IP Host Blocked',
        reason: 'Direct IP-address website links are blocked; use verified HTTPS domains.',
      );
    }

    return UrlSecurityResult(
      isSafe: true,
      statusLabel: 'Safe HTTPS Link',
      reason: 'Encrypted HTTPS domain verified; no dangerous schemes or phishing patterns.',
      normalizedUri: uri,
    );
  }

  static bool _looksLikeRawIp(String host) {
    return RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) ||
        host.contains(':');
  }

  static bool _isPrivateOrRestrictedHost(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' ||
        h.endsWith('.local') ||
        h == '0.0.0.0' ||
        h == '::1' ||
        h == '[::1]') {
      return true;
    }
    final ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$')
        .firstMatch(h);
    if (ipv4 == null) return false;
    final a = int.tryParse(ipv4.group(1)!) ?? 0;
    final b = int.tryParse(ipv4.group(2)!) ?? 0;
    if (a == 10 || a == 127 || a == 0) return true;
    if (a == 169 && b == 254) return true;
    if (a == 192 && b == 168) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    return false;
  }

  /// Generates a SHA-256 integrity signature for exported JSON payloads.
  static String computePayloadSignature(String payload) {
    return sha256.convert(utf8.encode('meridian-sec-v1:$payload')).toString();
  }

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );
  static final RegExp _indianMobileRegex = RegExp(r'^[6-9]\d{9}$');

  /// Validates required 10-digit Indian mobile number (digits only, starts with 6-9).
  static ({bool valid, String reason}) validateIndianMobile(String raw) {
    final v = raw.trim();
    if (!_indianMobileRegex.hasMatch(v)) {
      return (valid: false, reason: 'Enter correct mobile number');
    }
    return (valid: true, reason: 'Valid mobile number');
  }

  /// Validates optional Mail ID: blank is allowed; if entered, must be a valid email.
  static ({bool valid, String reason}) validateOptionalEmail(String raw) {
    final v = raw.trim();
    if (v.isEmpty) {
      return (valid: true, reason: 'Optional');
    }
    if (!_emailRegex.hasMatch(v)) {
      return (valid: false, reason: 'Enter a valid mail id');
    }
    return (valid: true, reason: 'Valid mail ID');
  }

  /// Validates login identifier (Email, 10-digit Indian Mobile Number, or Username).
  static ({bool valid, String reason}) validateIdentifier(String raw) {
    final v = raw.trim();
    if (v.isEmpty) {
      return (
        valid: false,
        reason: 'Enter a valid Username, Mail ID, or Mobile Number.',
      );
    }
    final isEmail = _emailRegex.hasMatch(v);
    final isMobile = _indianMobileRegex.hasMatch(v);
    final isUsername = RegExp(r'^[a-zA-Z0-9._-]{3,32}$').hasMatch(v);
    if (isEmail || isMobile || isUsername) {
      return (valid: true, reason: 'Valid ID');
    }
    return (
      valid: false,
      reason:
          'Enter a valid Mail ID, 10-digit mobile number starting with 6-9, or Username.',
    );
  }

  /// Validates strong password rule:
  /// Starts with a Capital letter, includes lowercase letters, a special
  /// character, and at least one digit (e.g., Abc@123).
  static ({bool valid, String reason}) validateStrongPassword(String raw) {
    if (raw.length < 7) {
      return (
        valid: false,
        reason: 'Password must be at least 7 characters.',
      );
    }
    if (!RegExp(r'^[A-Z]').hasMatch(raw)) {
      return (
        valid: false,
        reason: 'First character of password must be a Capital letter.',
      );
    }
    if (!RegExp(r'[a-z]').hasMatch(raw)) {
      return (
        valid: false,
        reason: 'Password must include lowercase letters.',
      );
    }
    if (!RegExp(r'''[!@#$%^&*(),.?":{}|<>_\-+=\[\]\\\/~`]''').hasMatch(raw)) {
      return (
        valid: false,
        reason:
            'Password must include at least one special character.',
      );
    }
    if (!RegExp(r'[0-9]').hasMatch(raw)) {
      return (
        valid: false,
        reason: 'Password must include at least one number.',
      );
    }
    return (valid: true, reason: 'Strong password');
  }

  /// Validates strong numeric PIN lock (4 to 8 digits; rejects weak,
  /// repeated, or sequential digits like 1234, 12345678, 0000, 87654321).
  static ({bool valid, String reason}) validateStrongPin(String raw) {
    final pin = raw.trim();
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      return (
        valid: false,
        reason: 'PIN must be 4 to 8 numeric digits.',
      );
    }

    // Reject all identical digits (e.g. 0000, 111111, 9999)
    if (pin.split('').toSet().length == 1) {
      return (
        valid: false,
        reason: 'Weak PIN blocked: repeated digits like $pin are not allowed.',
      );
    }

    // Reject strict ascending or descending sequences (1234, 12345678, 4321, 987654)
    bool ascending = true;
    bool descending = true;
    for (int i = 1; i < pin.length; i++) {
      final prev = pin.codeUnitAt(i - 1);
      final curr = pin.codeUnitAt(i);
      if (curr - prev != 1) ascending = false;
      if (prev - curr != 1) descending = false;
    }
    if (ascending || descending) {
      return (
        valid: false,
        reason: 'Simple sequential PINs like $pin are not allowed. Choose a stronger PIN.',
      );
    }

    // Reject common repeating/keyboard patterns
    const weakSet = {
      '1212',
      '121212',
      '1010',
      '2020',
      '2024',
      '2025',
      '2026',
      '1122',
      '2233',
      '1100',
      '0011',
      '2580',
      '0852',
      '1357',
      '2468',
    };
    if (weakSet.contains(pin)) {
      return (
        valid: false,
        reason: 'Common PIN pattern "$pin" is not allowed. Choose a stronger PIN.',
      );
    }

    return (valid: true, reason: 'Strong PIN');
  }
}
