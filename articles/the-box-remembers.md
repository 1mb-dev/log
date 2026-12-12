---
title: The Box Remembers
description: A rebuild from the repo restores what was committed, not the fixes made on the server since.
date: "2026-12-12T08:00:00Z"
tags:
  - maintenance
  - ownership
categories:
  - Thoughts
draft: false
type: thought
---

Rebuild the box from the repo and everything comes up. The site serves. The health check passes.

Nothing runs the backup.

The backup was a cron line, added over SSH. There were two more like it: a config edited in place because that was quicker than a redeploy, and a firewall rule with no note on why.

Each was a fix. None of them made it back to the repo.

The old box remembered all three. It's the one that got deleted.
