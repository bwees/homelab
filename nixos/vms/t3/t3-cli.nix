{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:

let
  # renovate: datasource=github-release-attachments depName=pingdotgg/t3code
  tag = "v0.1.15";
  sha256 = "ea80913cdfb6c823614cac110dc86b32dc7a9fb3369cedacea029ef08414e7a4";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "t3";
  version = lib.removePrefix "v" tag;

  src = fetchurl {
    url = "https://github.com/pingdotgg/t3code/releases/download/${tag}/t3-${finalAttrs.version}-linux-x64.tar.gz";
    inherit sha256;
  };

  sourceRoot = "t3-${finalAttrs.version}-linux-x64";

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

  # Some bundled native modules are for musl or Vulkan, which this guest does not use.
  autoPatchelfIgnoreMissingDeps = true;

  # Stripping breaks the app that is embedded in the binary.
  dontStrip = true;

  installPhase = ''
    mkdir -p $out/libexec $out/bin
    cp -a . $out/libexec/t3
    ln -s $out/libexec/t3/t3 $out/bin/t3
  '';

  # T3 looks for its headless browser under this version. Bump it with `tag`, from
  # VERSION in apps/server/src/preview/PreviewBrowser.ts at the release tag.
  passthru.chromeVersion = "158.0.8127.88";

  meta = {
    description = "T3 Code";
    homepage = "https://t3.codes";
    mainProgram = "t3";
    platforms = [ "x86_64-linux" ];
  };
})
