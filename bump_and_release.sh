#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=true
elif [[ -n "${1:-}" ]]; then
  echo "Usage: $0 [--dry-run]" >&2
  exit 1
fi

VERSION_FILE="lib/version.dart"
PUBSPEC_FILE="pubspec.yaml"

if [[ ! -f "$VERSION_FILE" ]]; then
  echo "Error: $VERSION_FILE not found." >&2
  exit 1
fi

# Read current version from lib/version.dart (const String kAppVersion = 'X.Y.Z';)
CURRENT_VERSION="$(sed -nE "s/^const String kAppVersion = '([0-9]+\.[0-9]+\.[0-9]+)';$/\1/p" "$VERSION_FILE")"
if [[ -z "$CURRENT_VERSION" ]]; then
  echo "Error: Could not parse kAppVersion (expected MAJOR.MINOR.PATCH) from $VERSION_FILE." >&2
  exit 1
fi

IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT_VERSION"
NEW_PATCH=$((PATCH + 1))
NEW_VERSION="${MAJOR}.${MINOR}.${NEW_PATCH}"
TAG="v${NEW_VERSION}"

# Determine next pubspec build number (+N) for Android versionCode upgrades
CURRENT_BUILD="$(sed -nE 's/^version:[[:space:]]*[0-9]+\.[0-9]+\.[0-9]+\+([0-9]+)[[:space:]]*$/\1/p' "$PUBSPEC_FILE")"
if [[ -n "$CURRENT_BUILD" ]]; then
  NEW_BUILD=$((CURRENT_BUILD + 1))
else
  NEW_BUILD=1
fi

echo "Current version : ${CURRENT_VERSION} (pubspec build: ${CURRENT_BUILD:-none})"
echo "New version     : ${NEW_VERSION} (pubspec: ${NEW_VERSION}+${NEW_BUILD})"
echo "Release tag     : ${TAG}"

if [[ "$DRY_RUN" == true ]]; then
  echo "[dry-run] Would update $VERSION_FILE and $PUBSPEC_FILE, commit, push main, create tag $TAG, and push $TAG."
  exit 0
fi

# Safety checks before mutating repository
CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$CURRENT_BRANCH" != "main" ]]; then
  echo "Error: Must be on branch 'main' to release (currently on '${CURRENT_BRANCH}')." >&2
  exit 1
fi

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Error: Working tree has uncommitted changes. Please commit or stash them first." >&2
  exit 1
fi

if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
  echo "Error: Git tag '${TAG}' already exists locally." >&2
  exit 1
fi

# Update lib/version.dart
sed -i -E "s/^const String kAppVersion = '[0-9]+\.[0-9]+\.[0-9]+';$/const String kAppVersion = '${NEW_VERSION}';/" "$VERSION_FILE"

# Sync pubspec.yaml version (keeps Android versionName and versionCode up to date)
sed -i -E "s/^version:[[:space:]]*[0-9]+\.[0-9]+\.[0-9]+(\+[0-9]+)?[[:space:]]*$/version: ${NEW_VERSION}+${NEW_BUILD}/" "$PUBSPEC_FILE"

git add "$VERSION_FILE" "$PUBSPEC_FILE"
git commit -m "Bump version to ${NEW_VERSION}"
git push origin main

git tag "$TAG"
git push origin "$TAG"

echo "Released ${TAG} and pushed to origin (Android GitHub workflow triggered)."
