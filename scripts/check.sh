#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

extension() { npm --prefix extension run "$@"; }
edge() { npm --prefix services/edge run "$@"; }

edge build:css
git diff --exit-code --stat -- services/edge/src/_generated-css.ts
edge build:app
extension build
extension build:firefox

pnpm lint
pnpm typecheck
extension compile
edge types:check
edge typecheck
edge typecheck:app

pnpm test
extension test
edge test
edge test:runtime
python3 -m unittest discover -s services/agent-runner
EVAL_LIVE=0 node_modules/.bin/tsx scripts/eval/classify-eval.ts

if [[ -n "${CHROME:-}" ]]; then
  node scripts/ui-acceptance/review/backup-ui.mjs
  node scripts/ui-acceptance/review/whitelist-actions.mjs
  node scripts/ui-acceptance/review/detection-lifecycle.mjs
else
  echo '跳过扩展 UI 回归：缺少 CHROME（需 Chromium 和 playwright-core）'
fi

# Start scripts/ui-acceptance/unified-review/server.ts locally before opting in.
if [[ "${CHECK_ADMIN_UI:-}" == 1 ]]; then
  node scripts/ui-acceptance/unified-review/check.mjs
else
  echo '跳过待审队列 UI 回归：缺少 CHECK_ADMIN_UI=1（需本地 4318 服务和 agent-browser）'
fi
