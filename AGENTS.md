# AGENTS.md

## 家族设计（必读入口）

- 设计/UI 任务先加载 `tlai-product`，必读 `references/policy.md` 与 `references/design-standard.md`（理念、决策规则、UI 验收）。技能缺失时读取 ZCode 真源：macOS/Linux `~/Sync/ZCode/skills/tlai-product/`；Windows `D:/ZCode/skills/tlai-product/`。无法读取须报告规范未核验，不凭记忆跳过。
- 家族规范管共性；本仓现有设计、行为与 token 真源管具体值和产品差异。例外记回原契约，不复制家族规则或新增数值表；已有界面按下一次相关切片渐进对齐。
- 改界面先改原型、落账后实现；按家族 UI 清单与本仓当前技术线的既有门禁验收，原型对照和真实交互证据都要保留；对外宣传使用验收后的实物截图。

## 实现路由（agent 按任务读真源）

- 实现界面以 `design/prototype/` 为准：对照 HTML/CSS/JS 与实物截图验收，不依赖散文复述。
- Token/几何值真源 = `design/prototype/shared.css`（亮暗成对；无 shared.css 的仓 = design/prototype/ 各页样式）；`design/DESIGN.md` 只记语义名、用途与决策。
- 行为边界与跨平台一致性以 `design/DESIGN.md` 的不变式与平台差异节为准。
- 改界面先改原型再改实现（tlai-product）；动共享层（design/、shared/）先 issue 声明，同 commit 落契约。

## Current owner decision — 2026-11-18 quality-first

This product is in **non-commercial development**. The prior 2026-10/11 product pricing, trial, paid-feature, Free/Pro and family Permit/Commerce rollout decisions are canceled. Do not introduce checkout, subscriptions, activation, commercial entitlement, paid update windows or a paywall. Do not change source-license terms or release signing and identity verification. Prioritize product correctness, reliable native experience, recovery, bilingual README and truthful website claims. The [current family portfolio](https://github.com/turlamai/turlamai.github.io/blob/master/PORTFOLIO.md) governs every slice.


## Current desktop cutover — owner priority, 2026-12-11

Threadly is a free AGPL-3.0 Racket community forum reader. Glaze is the sole
desktop carrier (macOS, Windows, Linux); do not reintroduce another desktop
framework or a compatibility adapter. Native Swift/Kotlin mobile development
remains M4 roadmap, not current delivery. Issue #24 owns acceptance; the owner
prioritized removing the old carrier before completing the remaining UI.

- `racket/core/`: forum API, HTTP, cache and paths; `racket/reader-domain.rkt`,
  `racket/reading-state.rkt`, `racket/account-domain.rkt`,
  `racket/draft-domain.rkt`, `racket/auth.rkt`, `racket/ai.rkt`: standalone
  domain code; `racket/cli.rkt`: standalone CLI.
- `host/main.rkt` owns typed Glaze routes; `host/public/` owns desktop UI.
- `design/prototype/`, `design/DESIGN.md`, `docs/reader-design.md`
  retain interaction and reading contracts. Historical host references describe
  previous releases only. Copy guard for shared CSS; no new visual language.
- Do not bypass forum access rules, rate limits or suspended user API key
  issuance. Anonymous-first; no secrets in logs or frontend; account-scoped
  caches and drafts; no automatic forum writes. Preserve author and source URL.
- CLI/domain fixture tests precede Glaze installation. Run
  `raco make racket/cli.rkt host/main.rkt`, `raco test tests/`,
  `node --test tests/reader-web.test.mjs`. Build with
  `raco glaze build --entry host/main.rkt --name Threadly --identifier site.jrtx.threadly`.
- Release workflows intentionally fail closed during cutover. Keep the
  existing Ed25519 public key, key ID and app ID in `racket/update-trust.rkt`;
  integrate the qualified shared signed updater before enabling any release.
  Never substitute unsigned downloads, disable signature checks or claim
  development artifacts are installed/tested public releases.
- Keep VERSION and racket/version.rkt aligned. Do not reset version or delete
  historic tags/releases until the separately authorized replacement release.
- Pending: native launch/reader interaction (Linux packaged fixture gate added, not yet passed), safe external opener, full
  reading-position restoration, sign-in, composer/notifications/AI UI,
  package matrix and signed update qualification. Retired platform-specific
  implementation remains in Git history only.
- Public documentation is English plus complete Chinese paths; keep
  `README.md`, `README.zh-CN.md`, paired user guides and website promises
  aligned. No checkout, entitlement, subscription or paywall.
