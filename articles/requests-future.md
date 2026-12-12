---
title: Request's Future
description: Why one of npm's most depended-on libraries chose maintenance mode over catching up.
date: "2026-12-12T00:00:00Z"
tags:
  - open-source
  - maintenance
categories:
  - Links
draft: false
type: link
link_url: https://github.com/request/request/issues/3142
---

The issue is titled "Request's Past, Present and Future." Its author wrote request, an HTTP client for Node.js, in 2009. It was one of the first modules added to npm. By 2019, 41,000 modules depended on it, and it was downloaded 14 million times a week.

The plan was to stop adding. No new features, no breaking changes. Fixes from the committers still active, "no promises though."

Not because the work was done. The patterns at its core were out of date, and request was too widely used to change in any real way.

A change would put request "out of alignment with the thousands of blog posts and stack overflow responses that use `request`," and most of its dependents might not adopt it.

A version that caught up "is, effectively, a new module." The author had already explored that in a separate library, bent, "incompatible with `request` in every conceivable way."

Every tutorial and every answer that used request held a copy of its API. The repo was the one copy that could still change.

It was outvoted.
