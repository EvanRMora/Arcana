# Publishing Arcana

## Turn on the workflows

The CI and release workflows live in `packaging/` because the token used for this repo cannot write to `.github/workflows`. Move them once from your own machine:

    mkdir -p .github/workflows
    git mv packaging/ci.yml .github/workflows/ci.yml
    git mv packaging/release.yml .github/workflows/release.yml
    git commit -m "Enable the CI and release workflows."
    git push

## CurseForge

Creating the project and the token is free. Nothing here costs money.

1. Sign in at https://authors.curseforge.com with your CurseForge account (or create one; it is free).
2. Open https://authors.curseforge.com/#/projects/create/choose-game, pick World of Warcraft, class Addons, and fill in name (Arcana), summary, description, license (MIT), main category and a logo. The logo is `arcana-icon-256.png` from the design kit.
3. Open the new project and copy the numeric Project ID from the About Project box on its page.
4. In `Arcana.toc`, set `## X-Curse-Project-ID:` to that number. Commit and push.
5. Go to https://authors.curseforge.com/account/api-tokens, create a token named something like `arcana-github`, and copy it. It is shown once.
6. In the GitHub repo, open Settings > Secrets and variables > Actions > New repository secret. Name it `CF_API_KEY` and paste the token.
7. In the same Settings area, open Actions > General > Workflow permissions and choose Read and write permissions. The packager needs it to create the GitHub Release.
8. Tag and push a release with an annotated tag, for example:

        git tag -a v0.2.1 -m "v0.2.1"
        git push origin v0.2.1

9. Watch the Release workflow under the Actions tab. It runs the tests, builds `Arcana-<tag>-forever.zip`, attaches it to a GitHub Release, and uploads it to CurseForge for the Forever game version.
10. The first file puts the project into CurseForge moderation. It goes public once a moderator approves it.

While the project id is 0 or the secret is missing, the workflow still makes the GitHub Release and skips CurseForge.
