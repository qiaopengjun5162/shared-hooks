# 共享 Git hooks 规格（SDD）

## 问题

每个仓库各写一份提交前格式化配置，慢慢漂移；且常见写法
`cargo fmt --all -- --check` 只报错不修复、还扫全仓，格式化问题漏到 CI 才暴露。
云端 API 推送不跑本地钩子，required checks 不能因此撤掉。

## 方案

单独一个仓库 `shared-hooks` 放共享配置，各仓库的 `hk.pkl` 用 hk 的
Git 模块引用它（钉 tag），改共享仓一处、发新 tag，各仓改引用版本即生效：

```pkl
amends "hk:/git/github.com/qiaopengjun5162/shared-hooks@v0.2.0/hk/rust.pkl"
```

## 验收标准

- AC-1 共享配置只格式化本次提交的暂存文件，不跑 `cargo fmt --all`。
- AC-2 部分提交：同一文件暂存版与未暂存改动并存时，pre-commit 只格式化
  暂存版并重新暂存；未暂存改动逐字恢复到格式化后的暂存版之上
  （标记行含尾随空格不变）、不进提交。
  由 `scripts/test-partial-commit.sh` 实测，断言失败即非零退出。
- AC-3 试点仓 `hk.pkl` 引用共享仓 tag，`mise.toml` 声明 hk；
  与既有 pre-commit 框架不叠装同一格式化检查（试点仓移除旧 cargo-fmt
  检查项，clippy/nextest 等重检查保留原处）。
- AC-4 共享仓改动走 tag 发布；跟分支（`@~main`）只作可选，不作默认，
  避免共享仓一次推送同时改变所有仓的钩子行为。
- AC-5 本地钩子不替代 CI：云端 API 推送绕过钩子，required checks 保留。
- AC-6 TOML 格式化与 Rust 同口径：只格式化暂存 .toml、部分提交隔离
  未暂存改动，且必须带 `reorder_keys=true`（与 MoonPub 既有
  format-staged / pre-commit 入口等价）；不用 `Builtins.taplo_format`
  的 check_diff 修复路径（它不带 reorder_keys，会静默改口径）。
  消费仓 mise.toml 声明 taplo；无 .toml 暂存时该步不运行。

## 非目标

- 不在本仓放各项目自己的检查（clippy、测试、WASM 校验留在各仓）。
- MoonPub 仍本地开发；本仓只统一钩子配置，不改变开发分工。

## 来源

借 radiosilence/repo-tools issue #13 的形状（hk amend 共享配置、
部分提交隔离未暂存改动），配置为自写，未复制其代码。
hk 官方文档：https://hk.jdx.dev/configuration.html
