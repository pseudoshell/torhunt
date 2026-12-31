{
  lib,
  stdenv,
  buildNpmPackage,
  # dependencies
  nodejs_22,
  wl-clipboard,
  xclip,
  cmake,
  openssl,
  cacert,
}:

let
  libdatachannel = fetchFromGitHub {
    owner = "paullouisageneau";
    repo = "libdatachannel";
    tag = "v0.24.5";
    fetchSubmodules = true;
    hash = "sha256-rr3au3JMqLd/sjNtXtXY2mcuW0CeOgG+Xj2RgEQCWys=";
  };

  libdatachannelBuildDeps = stdenv.mkDerivation {
    name = "libdatachannel-build-deps";
    nativeBuildInputs = [
      nodejs_22
      cacert
    ];

    buildPhase = ''
      export HOME=$(mktemp -d)
      export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt    # needs cert for registry to resolve
      # copy package.json and package-lock.json to the build directory
      cp ${./package.json} package.json
      cp ${./package-lock.json} package-lock.json
      npm ci --ignore-scripts
      mkdir -p $out
      cp -r node_modules $out/
    '';

    dontUnpack = true;
    dontInstall = true;
    outputHashMode = "recursive";
    outputHash = "sha256-Psa2R99JFUHGCA3DsrKFYgC1D7KIY+Va/kDGuiRi/CQ=";
  };
in

buildNpmPackage (finalAttrs: {
  pname = "torhunt";
  # Taken from package.json so the flake cannot drift from the package again.
  version = (lib.importJSON ../package.json).version;
  # Built from the checkout that supplies the flake. The old pin fetched tag
  # v1.12.0 from GitHub and this repository has no tags at all, so the flake
  # could not evaluate.
  src = lib.cleanSource ../.;
  __structuredAttrs = true;
  strictDeps = true;

  nodejs = nodejs_22;
  npmDepsHash = "sha256-y1Q9PvI2PeWxuGuoQRSRN4qXgXFops3jA4QW75wkC80=";
  npmFlags = [ "--ignore-scripts" ]; # ignore-scripts for ip-set broken preinstall

  nativeBuildInputs = [ cmake ];
  buildInputs = [ openssl ];
  dontUseCmakeConfigure = true; # override cmake default (no configure script)

  postBuild = ''
    node scripts/postbuild.cjs
  '';

  # build node-datachannel, and wrap clipboard
  postInstall = ''
    pushd $out/lib/node_modules/torhunt/node_modules/node-datachannel

    # link shared nixpkgs openssl
    substituteInPlace CMakeLists.txt \
      --replace-fail \
      'set(OPENSSL_USE_STATIC_LIBS TRUE)' \
      'set(OPENSSL_USE_STATIC_LIBS FALSE)'

    # merge build deps
    mkdir -p node_modules
    cp -r ${libdatachannelBuildDeps}/node_modules/. node_modules/
    patchShebangs --build node_modules

    export npm_config_nodedir=${lib.getDev nodejs_22}

    # redirect node-datachannel
    node_modules/.bin/cmake-js compile \
        --CDFETCHCONTENT_SOURCE_DIR_LIBDATACHANNEL=${libdatachannel} \
        --CDFETCHCONTENT_FULLY_DISCONNECTED=ON

    # trim build tree
    find build -mindepth 1 -maxdepth 1 -not -name Release -exec rm -rf {} +
    find build/Release -mindepth 1 -not -name 'node_datachannel.node' -exec rm -rf {} +
    popd

    # wrap clipboard
    wrapProgram $out/bin/torhunt \
      --prefix PATH : ${
        lib.makeBinPath [
          wl-clipboard
          xclip
        ]
      }
  '';

  meta = {
    description = "Torhunt is a fast, distraction-free torrent search engine and downloader built for your terminal.";
    homepage = "https://github.com/pseudoshell/torhunt";
    changelog = "https://github.com/pseudoshell/torhunt/releases";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ghastrum ];
    mainProgram = "torhunt";
    platforms = lib.platforms.linux;
  };
})
