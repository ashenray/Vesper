# Security Policy

## Reporting a Vulnerability

If you discover a security issue in **Vesper** (macOS or Windows), please report it privately using GitHub's **[Private Vulnerability Reporting](https://github.com/ashenray/Vesper/security/advisories/new)** or open a minimal issue requesting private contact—please do not post exploit details publicly before a fix is released.

## Privacy & Permissions Guarantee

- **Zero sensitive permissions:** Vesper does not request Camera, Screen Recording, Accessibility, or Location permissions.
- **Zero telemetry:** Vesper sends no analytics or usage data. The only outbound network request is an optional, read-only check against GitHub Releases (`api.github.com/repos/ashenray/Vesper/releases/latest`) to notify you of updates.
- **Verifiable builds:** Official release binaries are built cleanly on GitHub-hosted runners directly from this repository's tagged source (`SHA256SUMS.txt` and GitHub Build Provenance attestations included starting with future releases).
