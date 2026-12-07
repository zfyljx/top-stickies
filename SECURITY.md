# Security Policy

## Supported versions

| Version | Supported |
| --- | --- |
| 1.1.x | Yes |
| < 1.1 | Best effort |

## Reporting a vulnerability

Please **do not open a public issue with exploit details**. Use GitHub's private vulnerability reporting:

1. Go to the repository's **Security** tab.
2. Choose **Advisories → Report a vulnerability**.
3. Include the app version, macOS version, and reproduction steps.

If private reporting is not enabled, open an issue that only says you have a security report and ask the maintainer to enable a private channel. Do not include personal note content, credentials, or full crash logs that may contain private data.

This is a small open-source project without a bug bounty. Reports are handled on a best-effort basis.

## Scope

TopStickies is a local macOS app. It has no network access, no account system, and no telemetry. Notes are stored locally at:

```text
~/Library/Application Support/TopStickies/
```

Relevant security considerations:

- Notes are stored **unencrypted at rest**. Anyone with access to your macOS account and disk can read them.
- The app uses a local ad-hoc code signature and is **not notarized**. Gatekeeper warnings are expected for downloaded builds; see the installation section in the README.
- Global shortcuts are registered with the system; the app does not request Accessibility or Screen Recording permissions.
- Exported files, backups, and screenshots may contain note content. Review them before sharing.

## Out of scope

- Gatekeeper warnings caused by the documented lack of notarization
- Issues that require an already-compromised macOS account or physical access
- Vulnerabilities in macOS system frameworks
