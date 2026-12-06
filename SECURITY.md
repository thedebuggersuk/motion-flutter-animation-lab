# Security policy

## Scope

MOTION is an **animation demonstration**. It has no backend, no accounts,
no network requests, no stored data and no real payment processing. The
voice orb does not record audio or call any speech or AI service. All
names, prices and orders are fictional.

The iOS build includes a WidgetKit extension that shows a local Live
Activity. It is started and ended by the app on the device and does not
use push notifications or any server.

Security reports are still welcome, for example:

- a dependency with a known vulnerability
- anything in the repository that looks like a secret, credential or real
  personal data
- a build or configuration problem that would make a derived app unsafe by
  default

## Supported versions

| Version | Supported |
| --- | --- |
| 1.0.x | Yes |
| Earlier | No |

## Reporting a vulnerability

**Please don't open a public issue for security problems.**

Report privately using GitHub's **Report a vulnerability** button
(Security → Advisories) on this repository. If that isn't available,
contact The Debuggers LTD via [thedebuggers.uk](https://www.thedebuggers.uk).

Please include:

- a description of the issue and its potential impact
- steps to reproduce it, or a proof of concept
- the affected version or commit

We aim to acknowledge reports within five working days and will keep you
updated on progress. We'll credit you in the release notes if you'd like.

## Building on MOTION

If you reuse MOTION's code in a real product, you are responsible for its
security. That includes:

- secure storage and transport of personal data (UK GDPR)
- PCI DSS compliance, which in practice means using a certified payment
  provider rather than handling card data yourself
- asking for microphone permission only when needed, and explaining why,
  if you connect the voice orb to real audio
- release signing and secret management (never commit keys or `.env`
  files)
