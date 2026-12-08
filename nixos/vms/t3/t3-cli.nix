{
  stdenv,
  autoPatchelfHook,
  src,
}:

stdenv.mkDerivation {
  name = "t3";
  inherit src;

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

    # T3 looks for its headless browser in a directory named after this Chrome version.
    chromeVersion=$(grep -aoE 'const VERSION = "[0-9.]+"' t3 | cut -d '"' -f 2)
    [[ $chromeVersion =~ ^[0-9.]+$ ]]
    mkdir -p $out/share/t3
    echo "$chromeVersion" > $out/share/t3/chrome-version
  '';

  meta = {
    description = "T3 Code";
    homepage = "https://t3.codes";
    mainProgram = "t3";
    platforms = [ "x86_64-linux" ];
  };
}
