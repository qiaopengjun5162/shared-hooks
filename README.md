# shared-hooks

所有仓库共用一份提交前格式化配置，改一处、各仓更新引用版本生效，
不再每仓各写一份慢慢漂移。

## 怎么用（每个仓库三步）

1. 仓库根目录加 `hk.pkl`，引用本仓的 tag：

   ```pkl
   amends "hk:/git/github.com/qiaopengjun5162/shared-hooks@v0.2.0/hk/rust.pkl"
   ```

   需要加本仓自己的步骤时，在下面继续写 `steps { ... }`。

2. `mise.toml` 声明工具，`mise install` 装好：

   ```toml
   [tools]
   hk = "2.19.0"
   taplo = "0.10.0"
   ```

   Rust 工具链需带 rustfmt（`rustup component add rustfmt`）；
   taplo 只在暂存了 .toml 时才会被调用（带 `reorder_keys=true`）。

3. 装钩子：`hk install`。之后每次 `git commit` 自动格式化暂存文件，
   未暂存的改动原样保留。

## 规则

- 只格式化本次提交的文件，不扫全仓。
- 共享配置改动发新 tag（如 v0.2.0），各仓改 `hk.pkl` 里的版本采用；
  不默认跟分支，避免一次推送同时改变所有仓行为。
- 本地钩子不替代 CI 的 required checks：云端 API 推送不跑本地钩子。
- 不要与 pre-commit 框架叠装同一格式化检查，二选一。

## 验证

`scripts/test-partial-commit.sh` 实测部分提交：同一文件暂存版被格式化进
提交、未暂存改动原样恢复。规格与验收见 `docs/spec.md`。
