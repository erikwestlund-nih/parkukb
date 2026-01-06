• Dropped a helper at scripts/build-container-dev.sh. It wraps the existing job build, defaults to ghcr.io/
  jhbiostatcenter/parkukb-analysis, and runs against linux/amd64 even on Apple Silicon. Populate ~/code/
  parkukb/.env with:

  GHCR_USERNAME=your-gh-user
  GHCR_TOKEN=ghp_your_pat

  (Optional overrides: REGISTRY, IMAGE_NAME, BUILD_ASSUME_YES.)

  Use it from the repo root:

  ./scripts/build-container-dev.sh --version 1.2.3 --skip-tests --yes

  It will cross-build, push to GHCR (adding --tag-latest if you want the alias), and leave the output image tagged
  ghcr.io/jhbiostatcenter/parkukb-analysis:1.2.3.
