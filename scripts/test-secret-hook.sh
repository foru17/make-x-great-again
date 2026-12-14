#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "FAIL $*" >&2
  exit 1
}
command -v gitleaks >/dev/null || fail '缺少 gitleaks，无法验证拦截'
root="$(cd "$(dirname "$0")/.." && pwd)"
repo="$(mktemp -d "$root/.secret-hook.XXXXXXXX")"
trap 'rm -rf -- "$repo"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
git init -q --template= "$repo"
cd "$repo"
hook=.git/hooks/pre-commit
mkdir -p .git/hooks
cp "$root/.githooks/pre-commit" "$hook"
[[ -x "$hook" ]] || fail '钩子不可执行'

node > suspect.txt <<'JS'
const { randomInt } = require('node:crypto');
const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
const suffix = Array.from({ length: 36 }, () => chars[randomInt(chars.length)]).join('');
console.log(['ghp', suffix].join('_'));
JS
git add -- suspect.txt
status=0
"$hook" >scan.log 2>&1 || status=$?
[[ "$status" == 1 ]] || fail "假令牌应被拦截，退出码 $status"
echo "PASS 暂存假 GitHub 令牌被拦截（退出码 $status）"

git rm -q --cached -- suspect.txt
echo 'Hello, world!' > safe.txt
git add -- safe.txt
"$hook" >scan.log 2>&1 || fail "无害文件被拦截，退出码 $?"
echo 'PASS 仅暂存无害文件时放行（退出码 0）'
