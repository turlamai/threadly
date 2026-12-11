# Contributing to Threadly

Read [AGENTS.md](AGENTS.md) and [migration issue #24](https://github.com/turlamai/threadly/issues/24).
Glaze is the only desktop carrier. Keep the Racket domain independently testable.

```sh
raco pkg install --auto --no-docs glaze
raco make racket/cli.rkt host/main.rkt
raco test tests/
node --test tests/reader-web.test.mjs
racket host/main.rkt
```

CI installs the exact Glaze pin from its workflow; use that pin when reproducing CI.
Do not edit generated artifacts or change the forum authentication model.
Respect the prototype, reader contract, existing license and trust identity.
Do not publish an installer until native and signed-update acceptance is complete.
