# eurooffice-nextcloud — Nix Package

Builds the [Euro-Office Nextcloud connector](https://github.com/Euro-Office/eurooffice-nextcloud) from source as a Nix package for use with NixOS `services.nextcloud`.

The connector links Nextcloud to a [Euro-Office DocumentServer](https://github.com/Euro-Office/DocumentServer) (an OnlyOffice-compatible document server), enabling in-browser editing of `.docx`, `.xlsx`, and `.pptx` files.

**Tested on:** NixOS 25.11 · Nextcloud 33

> **Note on the app ID:** At v10.0.0 the connector's `appinfo/info.xml` still declares `<id>onlyoffice</id>` for backward compatibility. The NixOS `extraApps` key must match this ID, so use `onlyoffice` as the key (see usage below). A future release will rename it to `eurooffice`.

---

## Usage

### Add to your flake

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    eurooffice-nextcloud.url = "github:yourname/eurooffice-nextcloud-nix";
  };

  outputs = { nixpkgs, eurooffice-nextcloud, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ({ pkgs, system, ... }: {
          services.nextcloud = {
            enable  = true;
            package = pkgs.nextcloud33;

            extraApps = {
              # app ID is "onlyoffice" at v10.0.0 — see note above
              onlyoffice = eurooffice-nextcloud.packages.${system}.default;
            };
            extraAppsEnable = true;
          };
        })
      ];
    };
  };
}
```

### Without flakes (callPackage)

```nix
services.nextcloud.extraApps = {
  onlyoffice = pkgs.callPackage (pkgs.fetchFromGitHub {
    owner  = "yourname";
    repo   = "eurooffice-nextcloud-nix";
    rev    = "main";
    hash   = "sha256-..."; # fill in with nix-prefetch-github
  } + "/eurooffice-nextcloud.nix") {};
};
```

---

## Configure the connector

After the VM boots with the new config, apply the DocumentServer settings via `nextcloud-occ`:

```bash
nextcloud-occ config:app:set onlyoffice DocumentServerUrl         --value="https://your-euro-office-host"
nextcloud-occ config:app:set onlyoffice DocumentServerInternalUrl --value="http://euro-office.internal/"
nextcloud-occ config:app:set onlyoffice StorageUrl                --value="https://your-nextcloud-host/"
nextcloud-occ config:app:set onlyoffice jwt_secret                --value="<JWT_SECRET>"
nextcloud-occ config:app:set onlyoffice jwt_header                --value="Authorization"
```

### Automate with a NixOS systemd service

```nix
systemd.services.nextcloud-configure-eurooffice = {
  description = "Configure Euro-Office connector in Nextcloud";
  wantedBy    = [ "multi-user.target" ];
  after       = [ "nextcloud-setup.service" ];
  unitConfig.ConditionPathExists = "/etc/secrets/eurooffice.env";

  serviceConfig = {
    Type            = "oneshot";
    RemainAfterExit = true;
    EnvironmentFile = "/etc/secrets/eurooffice.env";  # contains: JWT_SECRET=<hex>
    ExecStart = pkgs.writeShellScript "configure-eurooffice" ''
      set -euo pipefail
      export PATH="/run/current-system/sw/bin:$PATH"
      nextcloud-occ config:app:set onlyoffice DocumentServerUrl         --value="https://your-euro-office-host"
      nextcloud-occ config:app:set onlyoffice DocumentServerInternalUrl --value="http://euro-office.internal/"
      nextcloud-occ config:app:set onlyoffice StorageUrl                --value="https://your-nextcloud-host/"
      nextcloud-occ config:app:set onlyoffice jwt_secret                --value="$JWT_SECRET"
      nextcloud-occ config:app:set onlyoffice jwt_header                --value="Authorization"
    '';
  };
};
```

---

## Updating to a newer version

```bash
./update-eurooffice-app.sh
```

The script checks GitHub for a newer release tag, then automatically recomputes the source hash and npm dependencies hash. One manual step remains for the PHP vendor hash:

1. Run `nixos-rebuild switch` — the build fails and prints the correct hash
2. Paste the `got:` value into `outputHash =` in `eurooffice-nextcloud.nix`
3. Run `nixos-rebuild switch` again — succeeds

---

## First-time hash setup (after cloning)

The three hashes in `eurooffice-nextcloud.nix` are pre-populated for v10.0.0. If you need to reset them (e.g. the store entry was garbage-collected), run `update-eurooffice-app.sh` or follow the inline comments in the `.nix` file.

---

## How it builds

| Stage | Tool | Output |
|-------|------|--------|
| Source | `fetchgit` + submodules | App source + document format assets |
| JavaScript | `buildNpmPackage` (Node 20, Vite) | 9 JS bundles → `js/` |
| PHP vendor | Fixed-output derivation + Composer | `firebase/php-jwt` → `vendor/` |
| Assembly | `stdenv.mkDerivation` | Final Nextcloud app directory |
