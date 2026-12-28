# Setup

Every manual step that can't be automated. Add steps as part of the change that needs them: numbered
steps, full paths, every command in a code block.

## 1. Tools

1. **XcodeGen**
   ```bash
   brew install xcodegen
   ```
2. **Supabase CLI**, only for Keys that go to Supabase. Orbit looks for it in `/opt/homebrew/bin` and `/usr/local/bin`.
   ```bash
   brew install supabase
   ```
   Then sign in once:
   ```bash
   supabase login
   ```

## 2. Cards

1. Orbit reads `~/brain/cards/` (the Obsidian vault in iCloud Drive). The folder and its cards already
   exist; on a new Mac, wait for iCloud Drive to download the vault.
