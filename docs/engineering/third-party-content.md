# Third-party content and attribution

This page is the rule for everything in this repository that we did not write
ourselves: code, shaders, formulas, palettes, images, fonts, text and data. It
also gives the steps to add a shader from Shadertoy.

The record of what we use is [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md).
The test `test/docs/third_party_notices_test.dart` checks that record.

This page is an engineering rule, not legal advice. When a case is not covered,
stop and ask the owner.

## The rule

1. **Attribute everything.** Each piece of third-party material has one row in
   `THIRD_PARTY_NOTICES.md`, in the same pull request that adds the material.
   This includes material whose licence does not require credit (for example
   CC0), and it includes techniques, papers and visual ideas that we used
   without copying code.
2. **Know the licence before you copy.** Do not copy material whose licence you
   have not read. "No licence stated" is not permission.
3. **Use only licences from the allowed table,** or a written permission from
   the author.
4. **Keep the author's notice.** If the source has a copyright or licence
   notice, keep it in the file.
5. **Mark the file.** A file that holds third-party material starts with a
   comment that names the registry row:
   `// Third-party: <row id>, see THIRD_PARTY_NOTICES.md`.
6. **Say what changed.** If you changed the material, say so in the row
   ("adapted": what changed). Creative Commons licences require this.
7. **Do not copy what you may not use.** If the licence does not allow use, you
   may still write your own version of the idea. Follow the clean-room steps
   below, and still add a credit row.

## Allowed licences

The app is Apache-2.0 and ships on Google Play and F-Droid. A licence must fit
both.

| Licence of the source | May we copy it? | Conditions |
| --- | --- | --- |
| CC0, public domain, Unlicense, WTFPL | Yes | Add a credit row. |
| MIT, BSD, ISC, Apache-2.0, Zlib | Yes | Keep the copyright and licence notice. Add a row. |
| Permissive notice-only terms (including Takuya Ooura’s FFT terms and the Wide Open License) | Yes | Keep the notice, give credit or refer to the original as the terms specify. Add a row. No copyleft, non-commercial or no-derivatives terms. |
| CC BY 3.0 or 4.0 | Yes | Row with title, author, source link, licence link and what changed. The credit must also be visible to users of the app. |
| CC BY-SA | Only with an owner decision | The copied file and what is derived from it stay under CC BY-SA. Record the decision in the row. |
| CC BY-NC, CC BY-NC-SA | No | Not without written permission from the author. |
| Any "NoDerivatives" (ND) licence | No | A port is a change. |
| "All rights reserved" without a licence grant, other custom terms, or no licence stated | No | Not without written permission from the author. |
| GPL, LGPL, AGPL | No | Ask the owner. |

A written permission is an e-mail or message from the author that names the
work, the app and the licence terms that the author gives us. Save it as a file
under `docs/licenses/permissions/` and link it from the registry row.

## What a registry row holds

| Field | Content |
| --- | --- |
| Id | Short, stable, lower case with hyphens. Files refer to it. |
| Files | Every repository path that holds the material. |
| Work | Title of the source work. |
| Author | Name or handle of the author. |
| Source | Link to the exact page or commit. |
| Licence | Licence name and version, with a link. For a permission: "permission", with a link to the saved file. |
| Use | One of: `verbatim`, `adapted` (say what changed), `technique` (method used, no code copied), `inspiration` (visual idea only), `reference` (paper or book for the mathematics). |

## Credit that users can see

In the app, **Settings > About > Licences and credits** shows the registry credits alongside the software package licences.

## Add a shader from Shadertoy

A shader on Shadertoy has the licence that its author chose. The page shows it
next to the author's name, or the code starts with a licence comment. With no
licence stated, Shadertoy's terms set a default; read the current terms page
before you rely on it. In the past the default was CC BY-NC-SA, which is in the
"No" rows above.

1. **Record the facts.** Title, author, shader id, link, date, and the licence
   exactly as the page or the code states it. If you cannot read the page, stop.
2. **Check the structure.** The app runs one fragment pass. A shader that uses
   buffers, feedback between frames, textures, cubemaps, sound or keyboard
   input does not fit without a redesign.
3. **Choose the path from the licence.**
   - Licence in a "Yes" row: port it (step 4).
   - Licence in a "No" row: ask the author for permission. With a saved
     permission, port it (step 4). Without one, use the clean-room path
     (step 5) or do not add it.
4. **Port.**
   - Keep the author's notice at the top of the `.frag` file, then the
     `// Third-party:` line, then a line that says what you changed.
   - Map the Shadertoy inputs to the app's uniform layout. Do not add sampler
     inputs.
   - Bound the work for each pixel (step and iteration budgets) and test the
     slider maxima.
   - Add the registry row with `Use: adapted`.
   - Add the module as described in "Adding New Fractals" in
     [CONTRIBUTING.md](../../CONTRIBUTING.md), with its tests and its provenance
     stage.
5. **Clean-room version.**
   - The person or agent that writes the shader must not read the source code.
     Work from a written description of the picture: shapes, motion, colours.
   - Do not copy code, its structure, its names or its constants.
   - Add a registry row with `Use: inspiration`, the title, the author and the
     link. A credit is owed for the idea, even when no licence requires it.
   - `research/shadertoy-scySRd-glowmarcher/report.md` is a worked example.
6. **In the pull request,** state the licence, the path that you chose and the
   registry row id.

## What the test checks

`flutter test test/docs/third_party_notices_test.dart`:

- Each path in the registry exists.
- Each row has an id, an author or the word "unknown", a source, a licence and
  a use from the list above.
- A file under `shaders/`, `lib/`, `web/` or `assets/` that contains a
  `Third-party:` line, a `shadertoy.com/view/` link, an `SPDX-License-Identifier`
  line, or a `Copyright` line of another holder is listed in a registry row.

The test cannot know about material that carries no such mark. The rule above
still applies to it.
