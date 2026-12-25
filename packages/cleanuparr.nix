{ lib
, stdenv
, fetchzip
, autoPatchelfHook
, makeWrapper
, icu
, openssl
, zlib
}:

stdenv.mkDerivation rec {
  pname = "cleanuparr";
  version = "2.11.4";

  src = fetchzip {
    url = "https://github.com/Cleanuparr/Cleanuparr/releases/download/v${version}/Cleanuparr-${version}-linux-amd64.zip";
    hash = "sha256-fV/I5M8uappVauKfYwgN9FbFwmNG64k+rvHMwFF7i2g=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    icu
    openssl
    zlib
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/cleanuparr" "$out/bin"
    cp -r . "$out/share/cleanuparr/"
    makeWrapper "$out/share/cleanuparr/Cleanuparr" "$out/bin/cleanuparr" \
      --chdir "$out/share/cleanuparr" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ stdenv.cc.cc.lib icu openssl zlib ]}"
    runHook postInstall
  '';

  meta = {
    description = "Advanced download manager for the Servarr ecosystem (queue cleanup, malware blocker, orphan removal)";
    homepage = "https://github.com/Cleanuparr/Cleanuparr";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "cleanuparr";
    platforms = [ "x86_64-linux" ];
  };
}
