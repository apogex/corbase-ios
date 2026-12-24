# Security Policy

## Supported Versions

Security fixes are prioritized for the latest release on the `main` branch (`1.0.x`).

| Version | Supported |
| :--- | :---: |
| `1.0.x` | Yes |
| `< 1.0.0` | No |

## Reporting a Vulnerability

Please **do not** report security vulnerabilities through public GitHub issues or pull requests.

Instead, report vulnerabilities privately using either:
- **GitHub Security Advisories:** [github.com/apogex/corbase-ios/security/advisories/new](https://github.com/apogex/corbase-ios/security/advisories/new)
- **Email:** `info@corbase.app`

When reporting an issue, please include:
- App version, iOS version, and reproduction steps.
- Minimal proof of concept or relevant configuration details.
- Potential impact (data exposure, sandbox escape, ZIP path traversal, etc.).

**Important:** Never attach personal Apple Health exports (`corbase-*.zip`, `export.zip`), GPX tracks, signing certificates, provisioning profiles, or `Config/LocalSigning.xcconfig` to any report.

## Response Timeline

We aim to acknowledge reports within **5 business days** and provide an assessment or fix plan as soon as practical for a solo-maintained open-source project.

## Local Security Architecture

- **Zero network / zero SDKs:** the app makes no outbound network requests and includes no analytics, crash-reporting, or third-party SDKs.
- **Read-only HealthKit:** authorization requests use `toShare: []`; no data is written to or modified in Apple Health.
- **File protection:** staged and exported files apply `FileProtectionType.completeUntilFirstUserAuthentication`.
- **ZIP integrity & safety:** both archive writers sanitize entry paths against Zip Slip traversal and throw `ZipWriterError.archiveTooLarge` if entry count exceeds `UInt16.max` (65,535).
- **AppIntent authentication:** `ExportHealthDataIntent` sets `authenticationPolicy = .requiresAuthentication` so exports cannot be triggered from the Lock Screen.
- **Safe folder handoff & cleanup:** custom folders use security-scoped bookmarks with `NSFileCoordinator`; iCloud Drive uses `setUbiquitous`; temporary staging files are purged on a 30-minute TTL with an active `.active` heartbeat marker.
