# Backup and restore

<Status kind="offline" />

A backup is a single file that you keep wherever you like.

## Export

More → **Backup** → **Export** saves collection, teams, filter presets and settings as one
file. The catalog is not included – every installation ships with it.

Optionally set a **password**: the file is then encrypted (AES-256-GCM). The password cannot be
recovered; without it the backup cannot be opened.

## Restore

More → **Backup** → **Import**, choose the file and, if needed, enter the password. Before
anything changes you see a preview, then choose:

- **Merge** – keeps your current data and adds or updates from the backup (newer marks win).
- **Replace** – your current personal data becomes exactly the backup.

::: tip Moving to a new device
Export on the old device, install myDex on the new one, import with **Replace**. Or use
[sync](../self-host/) to keep both devices up to date.
:::

Updating or uninstalling myDex on a computer does not delete your data – see
[Install](../install/#where-your-data-lives).

Format details: [ADR 0010](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0010-backup.md).
