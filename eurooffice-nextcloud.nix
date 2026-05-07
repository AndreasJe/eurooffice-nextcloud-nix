# TAPPaaS — Euro-Office Nextcloud connector
# App ID: eurooffice | Requires: Nextcloud ≥ 33
# Source: https://github.com/Euro-Office/eurooffice-nextcloud
#
# FIRST-TIME SETUP — three hashes must be populated before building:
#
#   1. src hash:
#        nix-shell -p nix-prefetch-git --run \
#          "nix-prefetch-git --fetch-submodules \
#           https://github.com/Euro-Office/eurooffice-nextcloud v10.0.0"
#      → paste the "hash" value into `hash =` below
#
#   2. npmDepsHash:
#        nix-shell -p prefetch-npm-deps --run \
#          "prefetch-npm-deps /path/to/fetched-src/npm-shrinkwrap.json"
#      (use the "path" from step 1 as /path/to/fetched-src)
#      → paste the result into `npmDepsHash =` below
#
#   3. vendorHash (PHP composer):
#      Set outputHash = lib.fakeHash below, then run:
#        update-module nextcloud
#      The build will fail and print "got: sha256-...". Paste that value here.
#
# To update to a newer version: run ./update-eurooffice-app.sh
{ lib, stdenv, fetchgit, buildNpmPackage, nodejs_20, php, phpPackages }:

let
  version = "10.0.0";

  src = fetchgit {
    url = "https://github.com/Euro-Office/eurooffice-nextcloud";
    rev = "v${version}";
    # Step 1: nix-shell -p nix-prefetch-git --run "nix-prefetch-git --fetch-submodules URL v10.0.0"
    hash = "sha256-JfLbaQfLoufFWsZ6NMBP4+vnaGfh0PQs1D+38Y02Yys=";
    fetchSubmodules = true;
  };

  # Build Vite JS assets (9 entry points → js/)
  jsBuild = buildNpmPackage {
    pname = "eurooffice-nextcloud-js";
    inherit version src;
    nodejs = nodejs_20;
    # Step 2: nix-shell -p prefetch-npm-deps --run "prefetch-npm-deps <src-path>/npm-shrinkwrap.json"
    npmDepsHash = "sha256-xgqwQSekV8nVrx34WHP1GpATWbJIPNxdBv4ZDTLx67k=";
    dontNpmInstall = true;
    buildPhase = "npm run build";
    # @nextcloud/vite-config outputs bundles to js/ — expose that as $out
    installPhase = "cp -r js $out";
  };

  # Fixed-output derivation for PHP vendor (firebase/php-jwt).
  # Network is allowed but the result is hash-verified.
  # Step 3: set outputHash = lib.fakeHash; run build; paste "got:" value here.
  phpVendor = stdenv.mkDerivation {
    name = "eurooffice-nextcloud-vendor-${version}";
    inherit src;
    nativeBuildInputs = [ php phpPackages.composer ];
    outputHashAlgo = "sha256";
    outputHashMode = "recursive";
    outputHash = "sha256-svZMnggv1kE66ZDm8oWlAB7mUBocL9elfPPJMOh187g=";
    buildPhase = ''
      HOME="$TMPDIR" composer install \
        --no-dev \
        --optimize-autoloader \
        --no-interaction \
        --no-scripts
    '';
    installPhase = "cp -r vendor $out";
  };

in
stdenv.mkDerivation {
  pname = "nextcloud-app-eurooffice";
  inherit version src;

  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    for d in appinfo assets css img l10n lib licenses screenshots templates; do
      [ -d "$d" ] && cp -r "$d" "$out/$d"
    done
    cp -r "${jsBuild}" "$out/js"
    cp -r "${phpVendor}" "$out/vendor"
    runHook postInstall
  '';

  meta = {
    description = "Euro-Office connector for Nextcloud — edit documents with Euro-Office DocumentServer";
    homepage = "https://github.com/Euro-Office/eurooffice-nextcloud";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux;
  };
}
