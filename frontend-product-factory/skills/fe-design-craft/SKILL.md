---
name: fe-design-craft
description: >-
  Guidance for distinctive, intentional visual UI design, typography, color token systems,
  micro-interactions, and clear active-voice UX copywriting that avoids generic AI-generated
  template defaults.
license: Apache-2.0
---

# Frontend Visual Design Craft & UX Microcopy

> Adapted from [anthropics/skills](https://github.com/anthropics/skills) (`frontend-design`, Apache-2.0) and [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) (`web-design-guidelines`).

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md).

## 1. Ground Every Visual Choice in the Product's Domain

- Before writing CSS/JSX, define a compact **Design Plan** specific to the subject matter (an internal accounting workspace, a children's learning app, and a developer telemetry dashboard must NOT share the same aesthetic):
  1. **Palette**: 4–6 semantic CSS tokens (`--bg`, `--surface`, `--ink`, `--muted`, `--accent`, `--border`) with clean light/dark parity and WCAG >= 4.5:1 text contrast.
  2. **Typography**: 1 or 2 deliberate font families (distinct display vs body if two), clear type scale, body line lengths <= 80 characters.
  3. **Layout & Hierarchy**: One focal point per screen; spend boldness in one place and keep surrounding chrome disciplined.
- **Two-pass self-critique**: Review your plan against the brief before coding — if any choice feels like a generic default you would emit for any prompt, revise it deliberately.

## 2. Reject Common "AI Template Slop" Tells

Unless the user's brief explicitly asks for them, avoid these overused defaults:
- Identical rounded cards with the same drop shadow and gradient washes slapped onto every section.
- Tracked-out `ALL-CAPS` eyebrow labels above every heading or unnecessary `01 / 02 / 03` markers on non-sequential content.
- Styling a single random word in every headline with italic/accent color, or appending `→` to every link and button.
- Scattered fade-and-slide-up animations on every card — reserve motion for purposeful user feedback (opening, expanding, confirming) and respect `prefers-reduced-motion`.

## 3. Clear, Active-Voice UX Copywriting

- Write from the user's mental model, not database tables ("Notification preferences", not "Webhook entity config").
- Use specific active verbs on CTAs ("Save changes", "Create invoice" — not vague "Submit") and keep action vocabulary consistent across buttons, dialogs, and confirmation toasts ("Publish" → "Published").
- Treat empty states as clear invitations to act, and error states as direct instructions explaining what failed and how to recover without apologizing or exposing raw stacktraces.

## Verification

- Inspect rendered output across Desktop (`1280×800`) and Mobile (`390×844`) viewports; confirm crisp typography, intentional spacing hierarchy, zero horizontal overflow, and visible keyboard focus rings.
