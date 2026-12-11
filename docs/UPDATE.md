# Update contract — Glaze cutover

The new desktop development line does not check or install updates. The production
release workflows intentionally fail closed pending integration of the qualified
shared Glaze/Waybill signed update pipeline. Historical released clients retain
their own update contract; use their version-specific documentation.

The existing Ed25519 public trust root, key ID and application ID are preserved in
`racket/update-trust.rkt`. The private key remains outside the repository.
No unsigned fallback is permitted. Before enabling releases, test signature and
artifact digest verification, tampering rejection, exact package selection,
installation recovery and restart on every supported channel. Follow the
[family release standard](https://github.com/turlamai/turlamai.github.io/blob/master/docs/RELEASE-STANDARD.md).
