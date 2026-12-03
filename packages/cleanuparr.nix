{ lib
, stdenv
, fetchzip
, autoPatchelfHook
, makeWrapper
, icu
, openssl
, zlib
}:

# Cleanuparr has no nixpkgs package and no distro package: the supported
# non-Docker install is the self-contained linux-amd64 zip from GitHub
# Releases (a ~190 MB single-file .NET binary plus wwwroot). We fetch that
# zip pinned by hash rather than buildDotnetModule from source: the
# upstream release IS the tested artifact, and a source build would need
# a full nuget lockfile for no reproducibility gain here.
#
# The binary is a generic-linux ELF: autoPatchelfHook rewrites its
# interpreter and rpath. Runtime deps observed by actually running it:
# libstdc++ (stdenv.cc.cc.lib), libicu (deliberately NOT
# DOTNET_SYSTEM_GLOBALIZATION_INVARIANT: Cleanuparr sorts and parses
# French release/file names), libssl.so.3 and zlib.
stdenv.mkDerivation rec {
  pname = "cleanuparr";
  version = "2.11.3";

  src = fetchzip {
    url = "https://github.com/Cleanuparr/Cleanuparr/releases/download/v${version}/Cleanuparr-${version}-linux-amd64.zip";
    hash = "sha256-B4+Ni443Wg3U8AoCDEX7fqSHbofsD+oRe0pHbkwj/SE=";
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
    # The app serves wwwroot relative to its content root (the directory
    # the binary runs from): keep the whole release together under share/
    # and expose a wrapper that chdir's into it, so the systemd unit needs
    # no WorkingDirectory juggling and the store path stays read-only.
    mkdir -p "$out/share/cleanuparr" "$out/bin"
    cp -r . "$out/share/cleanuparr/"
    # libicu/libssl/zlib are dlopen'd by the .NET runtime at startup, so
    # they never appear in the ELF NEEDED list and autoPatchelfHook's
    # rpath does not cover them (observed: "Couldn't find a valid ICU
    # package" / "No usable version of libssl" crashes). LD_LIBRARY_PATH
    # is honored by dlopen, so export it through the wrapper instead.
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
