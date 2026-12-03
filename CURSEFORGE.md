# Publishing on CurseForge

## Turn on the release workflow

The workflow lives at `packaging/release.yml` because the token used to create this repo could not write to `.github/workflows`. Move it once from your own machine:

    git mv packaging/release.yml .github/workflows/release.yml
    git commit -m "Enable the release workflow."
    git push

## CurseForge

The release workflow builds the zip with the BigWigs packager on every `v*` tag and attaches it to a GitHub Release. It also uploads to CurseForge once both of these exist:

1. A CurseForge project. Create it at https://authors.curseforge.com (World of Warcraft, Addons), name it Arcana, and note the numeric Project ID shown on the project page.
2. An API token. Create one at https://authors.curseforge.com/account/api-tokens.

Then:

1. In `Arcana.toc`, replace `## X-Curse-Project-ID: 0` with the real ID.
2. In the GitHub repo, go to Settings > Secrets and variables > Actions and add a secret named `CF_API_KEY` with the token.
3. Commit, push, and push a new tag (for example `v0.1.1`). The workflow uploads the same zip to CurseForge for the Forever game version (the packager reads Interface 16001 from the TOC).

While the ID is 0 or the secret is missing, the packager skips CurseForge and only makes the GitHub Release.
