{
  lib,
  buildNpmPackage,
  importNpmLock,
  makeWrapper,
  nodejs,
}:

# Renovate updates package.json and package-lock.json. importNpmLock reads the hashes
# from the lockfile, so a version bump needs no Nix hash change.
let
  lock = lib.importJSON ./package-lock.json;
  cliPath = "lib/node_modules/simlock/dist/cli/main.js";
in
buildNpmPackage {
  pname = "simlock";
  version = lock.packages."node_modules/simlock".version;

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./package.json
      ./package-lock.json
    ];
  };

  npmDeps = importNpmLock { npmRoot = ./.; };
  npmConfigHook = importNpmLock.npmConfigHook;
  dontNpmBuild = true;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib
    cp -r node_modules $out/lib/node_modules
    makeWrapper ${lib.getExe nodejs} $out/bin/simlock --add-flags $out/${cliPath}
    runHook postInstall
  '';

  meta = {
    description = "Simlock CLI, which leases simulators and emulators from a Simlock gateway";
    homepage = "https://github.com/callstackincubator/simlock";
    license = lib.licenses.mit;
    mainProgram = "simlock";
  };
}
