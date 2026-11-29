# AyuGram reimplementation plan

1. Identify the closest official Telegram baseline; audit changed source, resources, tests, configuration and call sites, including features not named AYG. Complete the inventory before bulk implementation.
2. Specify each independent behavior and its errors, lifecycle, account boundaries, UI and verification. Document intentional privacy and correctness differences.
3. Prioritize observed presence and read events. Distinguish server read timestamps from local observation time; design account-scoped persistence, cleanup and default-on settings without overwriting an explicit user choice.
4. Implement independent vertical slices using Telegram's existing infrastructure. Exclude extra content filters and avoid copying reference code.
5. For each slice, run targeted unit/integration checks and an application build, inspect device behavior where possible, compare against the reference, and commit a coherent change.
6. Re-audit the source and integration points and document unverified behavior and limitations before claiming parity.

The reference's singleton, shared JSON and local clock fallback are not sufficient evidence of account isolation or exact read times. The reference has one commit. Its tree most closely matches official `release-13.0.0` among the checked release-13 tags; this is evidence for a comparison baseline, not proof of ancestry.
