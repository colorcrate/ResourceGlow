# ResourceGlow working rules

- Preserve unrelated work. Never discard local changes, force-push, or rewrite published history unless the owner explicitly asks.
- Before committing, review the working tree, run the relevant checks, and build the release package. Commit with a clear message, then push to `origin main`. Report the commit and push result.
- Keep development tools, tests, caches, and Git metadata out of the installed addon package. Include the source, required assets, player-facing documentation, licenses, and release notes.
- Keep player-facing docs and commit messages concise and useful. Release notes describe behavior rather than implementation; prefix bug fixes with `bugfix:`.
- Before collecting or importing outside data, check its license, terms, automation policy, and provenance. Record required permission and attribution. Do not collect or redistribute data when permission is unclear.
- The supported game is WoW Forever. Check its current API and interface version before changing compatibility claims. Guard APIs that can return secret values and avoid combat-restricted information.
- Keep `ResourceGlow.toc` version, release notes, and `vX.Y.Z` tags aligned. Never invent a CurseForge project ID or claim an upload succeeded.
- Release archives must be reproducible and contain only installed addon files. CurseForge publishing requires the real project ID and the `CF_API_TOKEN` Actions secret.
