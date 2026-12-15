---
title: The Last Caller
description: "Cutover is the middle of a migration. The old host's access log says when the last caller is gone."
date: "2026-12-15T08:00:00Z"
tags:
  - solo
  - maintenance
  - ownership
  - discipline
categories:
  - Essays
draft: false
banner: /static/img/banners/the-last-caller.png
---

Cutover went fine. The new system is live. DNS points at it. The migration is called done.

The old host is still answering. Its log is still filling.

The callers left behind never reach the new host. A client whose resolver still hands out the old address. A script with the old IP typed into it. A name on the old host nobody remembered to move.

None of them touches the new system, so the new system has no line about them.

A cache expires on its own. A hardcoded address and an unmoved name do not. They call until someone changes them or the host stops answering.

A webhook pointed at the old domain is different. Once its resolver cache expires, it resolves to the new host. If it fails there, the new log records it. The old log records the callers that still arrive.

The old host stays on the bill. It still needs patches, or a decision not to. It stays in the backup rotation, and its log stays open. Not for a day. Until the last caller stops.

That is the interval's cost: not twice the work. An open loop. A system you keep checking, quiet and not yet done.

After cutover, the old host's access log is the only complete record of what still calls it. Not of everything that ever did: the pre-move log also holds the callers that already left. Every caller still reaching it leaves a line, and most lines are noise. The ones that repeat are the ones that matter.

That log is the clock. Quiet is not a day without lines. Quiet is a gap longer than any gap the old log showed between one caller's repeats before the move, because a caller that runs once a month hides inside a month of quiet. And quiet counts only while the host is up and logging: a host that stopped logging is quiet too.

The migration ends the day the old log has been quiet longer than it ever was before the move.
