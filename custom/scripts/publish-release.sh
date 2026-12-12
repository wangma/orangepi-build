#!/usr/bin/env bash
#
# publish-release.sh - create the GitHub release for a built Orange Pi 4 Pro image
# and upload its assets (image, checksums, deb bundle, release notes).
#
# WHY THIS EXISTS
#   Images are 3+ GB (over GitHub's 2 GB per-asset limit) so they are only published
#   as compressed release assets, never committed to git. This keeps the release
#   self-contained: a downloader needs nothing from upstream, only the fork.
#
# AUTHENTICATION (one of)
#   export GITHUB_TOKEN=ghp_xxx      # classic PAT with 'repo' scope, or fine-grained
#                                    # token with "Contents: read and write"
#   gh auth login                    # then `gh auth status` succeeds
#
#   Run this script as the SAME user that did `gh auth login` (no sudo: root has its
#   own ~/.config/gh). The assets are only read, so ordinary user rights suffice.
#   Works with gh >= 2.4 (`gh api` is used for the release body, because
#   `gh release edit` only exists in newer releases and `gh release create
#   --verify-tag` is not available in 2.4.x - the tag is verified below instead).
#
# USAGE
#   custom/scripts/publish-release.sh                      # tag/asset dir derived
#   GITHUB_TOKEN=... custom/scripts/publish-release.sh
#   TAG=... ASSET_DIR=... custom/scripts/publish-release.sh
#
# EXPECTED ASSETS in $ASSET_DIR
#   Orangepi4pro_<rev>_ubuntu_jammy_server_linux<kver>.img.xz (+ .sha256)
#   orangepi4pro-jammy-<kver>-debs.tar.gz (+ .sha256)
#   RELEASE-NOTES.md
#
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
REPO_SLUG=${REPO_SLUG:-wangma/orangepi-build}
TAG=${TAG:-orangepi-build-orangepi4pro-jammy-20261212}
ASSET_DIR=${ASSET_DIR:-${REPO_ROOT}/output/releases/${TAG}}
NOTES=${NOTES:-${ASSET_DIR}/RELEASE-NOTES.md}
TITLE=${TITLE:-"Orange Pi 4 Pro - Ubuntu 22.04 jammy (Linux 6.6.98) CLI image"}

die() { echo "ERROR: $*" >&2; exit 1; }

[[ -d ${ASSET_DIR} ]] || die "asset dir not found: ${ASSET_DIR}"
[[ -f ${NOTES} ]] || die "release notes not found: ${NOTES}"

assets=()
while IFS= read -r f; do
	assets+=("${f}")
done < <(find "${ASSET_DIR}" -maxdepth 1 -type f \
	\( -name '*.img.xz' -o -name '*.img.xz.sha256' -o -name '*-debs.tar.gz' \
	   -o -name '*-debs.tar.gz.sha256' -o -name 'RELEASE-NOTES.md' \) | sort)
[[ ${#assets[@]} -gt 0 ]] || die "no release assets found in ${ASSET_DIR}"

# the tag must already exist locally and on the remote (created from `next`)
git -C "${REPO_ROOT}" rev-parse -q --verify "refs/tags/${TAG}" > /dev/null \
	|| die "tag ${TAG} missing locally - create it with: git tag -a ${TAG} -m '...'"
git -C "${REPO_ROOT}" ls-remote --tags origin "refs/tags/${TAG}" | grep -q . \
	|| die "tag ${TAG} not pushed to origin"

echo "==> repo    : ${REPO_SLUG}"
echo "==> tag     : ${TAG}"
echo "==> assets  :"
for f in "${assets[@]}"; do printf '    %-70s %s\n' "$(basename "${f}")" "$(stat -c %s "${f}")"; done

# release id of $TAG from a "list releases" JSON on stdin. `GET /releases/tags/<tag>`
# 404s for DRAFT releases (gh 2.4 and the API itself), and this script creates drafts,
# so listing is the only look-up that works in every state.
find_release_id() {
	python3 -c 'import sys,json
try:
	for rel in json.load(sys.stdin):
		if rel.get("tag_name") == sys.argv[1]:
			print(rel["id"])
			break
except Exception:
	pass' "${TAG}"
}

if command -v gh > /dev/null 2>&1 && gh auth status > /dev/null 2>&1; then
	echo "==> publishing with gh CLI"
	release_id=$(gh api "repos/${REPO_SLUG}/releases?per_page=100" 2>/dev/null | find_release_id || true)
	if [[ -n ${release_id} ]]; then
		echo "    release ${TAG} already exists (id ${release_id}), uploading assets"
	else
		# no --verify-tag here: gh < 2.5 lacks it, and the tag was checked above.
		# created as a draft so nobody sees an empty release while 650 MB uploads
		gh release create "${TAG}" --repo "${REPO_SLUG}" --draft \
			--title "${TITLE}" --notes-file "${NOTES}"
		release_id=$(gh api "repos/${REPO_SLUG}/releases?per_page=100" 2>/dev/null | find_release_id || true)
	fi
	gh release upload "${TAG}" "${assets[@]}" --repo "${REPO_SLUG}" --clobber
	# publish (and keep title/notes in sync); `gh release edit` only exists in
	# gh >= 2.5, so the API is used instead
	if [[ -n ${release_id} ]]; then
		gh api -X PATCH "repos/${REPO_SLUG}/releases/${release_id}" \
			-f name="${TITLE}" -f body="$(cat "${NOTES}")" \
			-F draft=false -F prerelease=false > /dev/null
	else
		echo "WARNING: could not read release id; check the release is not left as draft" >&2
	fi
	echo "OK: https://github.com/${REPO_SLUG}/releases/tag/${TAG}"
	exit 0
fi

[[ -n ${GITHUB_TOKEN:-} ]] || die "no gh auth and no GITHUB_TOKEN: export GITHUB_TOKEN=<PAT with repo scope>, or run 'gh auth login' as ${USER:-the current user} (not sudo)"

echo "==> publishing with GitHub REST API"
api="https://api.github.com/repos/${REPO_SLUG}"
auth=(-H "Authorization: Bearer ${GITHUB_TOKEN}" -H 'Accept: application/vnd.github+json')

release_id=$(curl -sS "${auth[@]}" "${api}/releases?per_page=100" 2>/dev/null \
	| find_release_id || true)

if [[ -z ${release_id} ]]; then
	echo "    creating release ${TAG} (draft, published after upload)"
	release_id=$(python3 -c 'import json,sys
print(json.dumps({"tag_name":sys.argv[1],"name":sys.argv[2],"body":open(sys.argv[3]).read(),"draft":True,"prerelease":False}))' \
		"${TAG}" "${TITLE}" "${NOTES}" \
		| curl -sS -X POST "${auth[@]}" -H 'Content-Type: application/json' --data @- \
			"${api}/releases" \
		| python3 -c 'import sys,json;print(json.load(sys.stdin).get("id",""))')
	[[ -n ${release_id} ]] || die "failed to create release ${TAG}"
else
	echo "    release ${TAG} already exists (id ${release_id}), uploading assets"
fi

# the upload endpoint refuses to overwrite: drop same-named assets of a rerun first
existing=$(curl -sS "${auth[@]}" "${api}/releases/${release_id}/assets?per_page=100" 2>/dev/null || true)
if [[ -n ${existing} ]]; then
	printf '%s' "${existing}" | python3 -c 'import sys,json
names=set(sys.argv[1:])
try:
	for a in json.load(sys.stdin):
		if a.get("name") in names:
			print(a["id"])
except Exception:
	pass' "${assets[@]##*/}" | while IFS= read -r id; do
		[[ -n ${id} ]] || continue
		echo "    replacing existing asset id ${id}"
		curl -sS --fail -X DELETE "${auth[@]}" "${api}/releases/assets/${id}" > /dev/null
	done
fi

for f in "${assets[@]}"; do
	name=$(basename "${f}")
	echo "    uploading ${name}"
	curl -sS --fail -X POST "${auth[@]}" -H 'Content-Type: application/octet-stream' \
		--data-binary @"${f}" \
		"https://uploads.github.com/repos/${REPO_SLUG}/releases/${release_id}/assets?name=${name}" \
		>/dev/null
done

echo "    publishing release"
curl -sS --fail -X PATCH "${auth[@]}" -H 'Content-Type: application/json' \
	-d '{"draft":false,"prerelease":false}' "${api}/releases/${release_id}" > /dev/null

echo "OK: https://github.com/${REPO_SLUG}/releases/tag/${TAG}"
