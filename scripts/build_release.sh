#!/usr/bin/env bash
# Compila el APK de release desde un árbol limpio y deja el commit en Crashlytics.
#
# Uso: scripts/build_release.sh [--x64]
#   --x64  agrega android-x64 (emuladores de PC). Las PDA solo necesitan arm64.
#
# Reglas (docs/plan_fix_crashes_1.7.10.md, fase 0):
#   - Sin cambios sin commitear: el APK tiene que corresponder a un commit.
#   - Cada APK distribuido lleva un build number (+N) que no se usó antes.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  echo "✗ Hay cambios sin commitear. Compila desde un worktree limpio." >&2
  git status --short --untracked-files=no >&2
  exit 1
fi

version="$(grep -E '^version:' pubspec.yaml | awk '{print $2}')"
tag="v${version}"
if git rev-parse -q --verify "refs/tags/${tag}" >/dev/null; then
  if [[ "$(git rev-list -n1 "${tag}")" != "$(git rev-parse HEAD)" ]]; then
    echo "✗ ${tag} ya existe en otro commit. Sube el build number en pubspec.yaml." >&2
    exit 1
  fi
fi

platforms="android-arm64"
[[ "${1:-}" == "--x64" ]] && platforms="android-arm64,android-x64"

sha="$(git rev-parse --short HEAD)"
echo "→ Compilando ${version} (${sha}) para ${platforms}"
flutter build apk --release \
  --target-platform="${platforms}" \
  --dart-define=GIT_SHA="${sha}"

git tag -f "${tag}" HEAD >/dev/null
echo "✓ APK listo: build/app/outputs/flutter-apk/app-release.apk"
echo "✓ Tag local ${tag} → ${sha} (sube el tag con: git push origin ${tag})"
