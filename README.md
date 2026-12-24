# Aristo: Billing & GST — Mobile App

Flutter app (Android & iOS) for the Aristo: Billing & GST SaaS — GST invoicing and Tally-style
double-entry accounting for Indian businesses. Backend: `billing_gst_web_api` (Laravel).

**Status:** documentation phase. Start with [CLAUDE.md](CLAUDE.md) and
[AI_KNOWLEDGE.md](AI_KNOWLEDGE.md); tasks and progress are in [TASKS.md](TASKS.md).

## Releasing to Google Play

Push a tag that contains `release-production` and GitHub Actions builds a signed App Bundle and
uploads it to the Play Console internal testing track:

```
git tag v1.0.0-release-production
git push origin v1.0.0-release-production
```

The x.y.z in the tag becomes the version name; the version code goes up by itself. Setup (upload
key, repository secrets, Play service account, first manual upload) is in
[.claude/skills/play-store-release/SKILL.md](.claude/skills/play-store-release/SKILL.md) and at
the top of [.github/workflows/play-store-release.yml](.github/workflows/play-store-release.yml).
