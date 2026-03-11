{ lib
, buildNpmPackage
, makeWrapper
, nodejs_22
, pkg-config
, python3
, sqlite
}:

let
  pythonEnv = python3.withPackages (ps: [
    ps.fastapi
    ps.uvicorn
    ps."python-dotenv"
    ps.requests
    ps.numpy
    ps.torch
    ps."sentence-transformers"
    ps.chromadb
    ps."rank-bm25"
    ps.nltk
    ps.tqdm
    ps.pydantic
  ]);
in
buildNpmPackage rec {
  pname = "paperless-ai";
  version = "1.0.0";

  nodejs = nodejs_22;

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
    mkdir -p $out/bin

    cat > $out/bin/paperless-ai <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

script_dir="$(dirname "$(readlink -f "$0")")"
install_dir="$(dirname "$script_dir")"

export RAG_SERVICE_URL="''${RAG_SERVICE_URL:-http://127.0.0.1:8000}"
export RAG_SERVICE_ENABLED="''${RAG_SERVICE_ENABLED:-true}"
export PAPERLESS_AI_RAG_PORT="''${PAPERLESS_AI_RAG_PORT:-8000}"

RAG_PID=""
cleanup() {
  if [ -n "''${RAG_PID}" ]; then
    kill "''${RAG_PID}" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

if [ "''${RAG_SERVICE_ENABLED}" = "true" ]; then
  "${pythonEnv}/bin/python" "$install_dir/lib/node_modules/${pname}/main.py" --host 127.0.0.1 --port "''${PAPERLESS_AI_RAG_PORT}" --initialize &
  RAG_PID="$!"
  sleep 2
fi

exec ${nodejs_22}/bin/node "$install_dir/lib/node_modules/${pname}/server.js"
EOF
    chmod +x $out/bin/paperless-ai

    makeWrapper ${nodejs_22}/bin/node $out/bin/paperless-ai-node \
      --add-flags "$out/lib/node_modules/${pname}/server.js"
    makeWrapper ${pythonEnv}/bin/python $out/bin/paperless-ai-rag \
      --add-flags "$out/lib/node_modules/${pname}/main.py"
  '';

  meta = with lib; {
    description = "AI based metadata generation for paperless-ngx";
    homepage = "https://github.com/clusterzx/paperless-ai";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "paperless-ai";
  };
}
