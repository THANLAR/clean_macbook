# Clean MacBook Dev Cleanup

`mac_dev_cleanup.sh` is a macOS-focused cleanup script for developer machines.
It removes caches, logs, and temporary artifacts across common toolchains to reclaim disk space.

## What it cleans

The script includes cleanup routines for:

- Xcode and simulator caches
- CocoaPods
- Flutter and Dart caches
- Android and Gradle caches
- Node (npm, yarn, pnpm, bun)
- Python tooling (pip, Poetry, Conda, uv)
- AI/dev tooling caches (VS Code, Cursor, LM Studio, Ollama temp)
- Homebrew caches
- Docker artifacts (optional)
- Rust/Cargo caches
- System logs and temporary cache files
- Misc dev caches (JetBrains, Android Studio, Go, Kubernetes, Terraform)

## Requirements

- macOS
- `zsh`
- Run as root via `sudo`

## Usage

Run from this folder:

```bash
sudo zsh mac_dev_cleanup.sh
```

Dry run (no deletion, prints what would be removed):

```bash
sudo zsh mac_dev_cleanup.sh --dry-run
```

Include Docker prune operations:

```bash
sudo zsh mac_dev_cleanup.sh --docker
```

Combine both:

```bash
sudo zsh mac_dev_cleanup.sh --dry-run --docker
```

## Safety notes

- Start with `--dry-run` to review planned deletions.
- The script targets cache/data locations and skips many critical files, but you should still review it before running.
- HuggingFace model cache is intentionally not deleted automatically.
- Ollama model blobs are preserved by default.

## Output

At completion, the script prints:

- Number of cleanup operations
- Estimated cache removed
- Free disk space before/after

## Disclaimer

Use at your own risk. Verify important local data and environment state before running cleanup on production/dev-critical machines.