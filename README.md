# editor-addons

The add-on catalog of [Editor](https://github.com/sudo-Oliver/Editor). The Add-ons panel of the editor reads `catalog.json` and installs from the releases of this repository.

## Trust

Add-ons are programs that run with your user rights and have no sandbox. Their permissions limit what they can ask the editor for, not what the program can do by itself.

The sha256 in the catalog protects a download from damage and from changes after it was listed. There are no signatures, so it does not say who wrote the add-on. Installing means trusting this repository. Source code of the add-ons is not public, only the binaries.

## Platforms

Only `darwin-arm64` for now.

## Catalog

```json
{
  "addons": [
    {
      "id": "editor-zotero",
      "name": "Zotero",
      "version": "0.1.0",
      "author": "Olli",
      "description": "What it does.",
      "api": 1,
      "permissions": ["read_project"],
      "downloads": {
        "darwin-arm64": { "url": "https://...tar.gz", "sha256": "..." }
      }
    }
  ]
}
```

The editor refuses an archive whose `addon.toml` does not state the same id, version and permissions. An entry for another `api` or platform stays hidden.

## Release

```sh
scripts/release.sh ../editor-zotero
```

The script builds the add-on, packs `addon.toml`, the icon and the program, creates the release `<id>-v<version>`, updates `catalog.json` and pushes it. It needs a clean tree here and in the add-on, and refuses a version that already has a release.
