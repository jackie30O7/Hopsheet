# Security policy

Hopsheet has Accessibility and Automation permissions on the Macs it runs on, so security problems matter.

## Reporting a vulnerability
Please **don't open a public issue**. Use GitHub's private reporting instead: [Report a vulnerability](https://github.com/jackie30O7/Hopsheet/security/advisories/new). Describe what an attacker could do and how to reproduce it.

## Supported versions
Only the latest release gets fixes. Update with the menu-bar icon → **Check for Updates…**.

## How updates are protected
The updater downloads from this repository's GitHub Releases over HTTPS and installs a build only if it passes the running copy's code-signing requirement (same identifier and signing certificate). Otherwise it only links to the release page.
