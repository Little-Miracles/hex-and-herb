---
inclusion: manual
---

# No secrets, no Russian (on-demand scan)

This is the manual, on-demand version of the "No secrets, no Russian" hook.
Run it from chat as the slash command `/no-secrets-no-russian`.

When this command is included, do the following and nothing else:

1. Run the scan script from the repo root:

   ```bash
   bash tool/hooks/no_secrets_no_russian.sh
   ```

2. Report its output back in the chat. The script scans `lib/`, `assets/`,
   `web/` and `.kiro/` for likely API keys / tokens / secrets and for
   Cyrillic text. The language-picker native names in
   `lib/data/languages.dart` and any runtime translations are allowed and are
   excluded from the Cyrillic check.

3. Do not change or "fix" any files. This is a report-only check: list the
   findings (file and line) so the author can decide what to do.
