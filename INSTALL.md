# Installing the store (macOS)

1. Open the profile:
   ```sh
   open policy/quine-store.mobileconfig
   ```
2. **System Settings → General → Device Management**: under **Downloaded**,
   open **Quine store for Chrome** and click **Install**. A newer profile
   replaces an older one.
3. In Chrome, `chrome://policy` → **Reload policies**. `ExtensionSettings`
   and `ExtensionInstallSources` should show **OK**.
4. `chrome://extensions`: the store's extensions appear, installed by your
   organization (**Update** there if they don't). For Signed Userscripts,
   open **Details** and turn on **Allow User Scripts**.

**To remove:** delete the profile in the same pane; Chrome drops its
extensions.
