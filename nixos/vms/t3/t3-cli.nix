{
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "t3";
  version = "0.1.14";

  src = fetchurl {
    url = "https://github.com/pingdotgg/t3code/releases/download/v${finalAttrs.version}/t3-${finalAttrs.version}-linux-x64.tar.gz";
    hash = "sha256-+n2sgfxD/iOg/Kmv8d+7067hw03oCBpcMFUkYVPO0NI=";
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

  # T3 looks for its headless browser under this version. Bump it with `version`, from
  # VERSION in apps/server/src/preview/PreviewBrowser.ts at the release tag.
  passthru.chromeVersion = "158.0.8127.88";

  meta = {
    description = "T3 Code";
    homepage = "https://t3.codes";
    mainProgram = "t3";
    platforms = [ "x86_64-linux" ];
  };
})
