# Installing the store (macOS)

1. Open the profile:
   ```sh
   open policy/quine-store.mobileconfig
   ```
2. **System Settings → General → Device Management**: under **Downloaded**,
   open **Quine store for Chrome and Firefox** (**…for Chrome** in older
   profiles) and click **Install**. A newer profile
   replaces an older one.
3. In Chrome, `chrome://policy` → **Reload policies**. `ExtensionSettings`
   and `ExtensionInstallSources` should show **OK**.
4. `chrome://extensions`: the store's extensions appear, installed by your
   organization (**Update** there if they don't). For GlobalOS, open
   **Details** and turn on **Allow User Scripts**.
5. Firefox (140 or later): restart it. `about:policies` should list
   `ExtensionSettings`, and the store's Firefox extensions appear in
   `about:addons`. For GlobalOS, click its toolbar icon, then **Allow
   user scripts…**.

**To remove:** delete the profile in the same pane; Chrome and Firefox
drop its extensions.

**Firefox without the profile:** download the `.xpi` from the store's
page and open it in Firefox; it updates itself from the store.
