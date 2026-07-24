# Security Policy

## Supported versions

Security fixes are provided for the latest published release.

| Version | Supported |
| --- | --- |
| 0.1.x | Yes |

## Reporting a vulnerability

Use GitHub's **Report a vulnerability** option in the repository Security tab.
Please include:

- A concise description and potential impact
- Reproduction steps
- The affected macOS and App Witness versions
- Relevant logs with personal paths and file contents removed

Please do not disclose the issue publicly until a fix is available. You can
expect an initial response within seven days.

## Scope

App Witness intentionally reads metadata from installation-relevant filesystem
locations. It does not upload reports, include analytics, or modify observed
files. Bugs that expose file contents, escape intended storage boundaries, or
permit untrusted data to execute are considered security issues.

