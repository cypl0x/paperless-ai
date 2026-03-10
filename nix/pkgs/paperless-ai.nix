{ lib
, buildNpmPackage
, makeWrapper
, nodejs_22
, pkg-config
, python3
, sqlite
}:

buildNpmPackage rec {
  pname = "paperless-ai";
  version = "1.0.0";

  src = lib.cleanSourceWith {
    src = ../..;
    filter = path: type:
      let
        relPath = lib.removePrefix ((toString ../..) + "/") (toString path);
        baseName = baseNameOf (toString path);
      in
      !(
        lib.hasPrefix ".git" relPath
        || lib.hasPrefix "docs/" relPath
        || lib.hasPrefix ".github/" relPath
        || lib.hasPrefix "OPENAPI/" relPath
        || lib.hasSuffix ".png" baseName
        || lib.hasSuffix ".webp" baseName
        || lib.hasSuffix ".zip" baseName
        || baseName == "Dockerfile"
        || baseName == "Dockerfile.rag"
        || baseName == "docker-compose.yml"
      );
  };

  npmDepsHash = "sha256-nAcI3L0fvVI/CdUxWYg8ZiPRDjF7dW+dcIKC3KlHjNQ=";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
    python3
  ];

  buildInputs = [ sqlite ];

  dontNpmBuild = true;

  postInstall = ''
    makeWrapper ${nodejs_22}/bin/node $out/bin/paperless-ai \
      --add-flags "$out/lib/node_modules/${pname}/server.js"
  '';

  meta = with lib; {
    description = "AI based metadata generation for paperless-ngx";
    homepage = "https://github.com/clusterzx/paperless-ai";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "paperless-ai";
  };
}
