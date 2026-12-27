# Agent instructions

A Youngblood app, written in Blood. The compiler version is pinned in `package.blood`.

- Run `blood guide` for the language and `blood guide std` for the standard library.
- Run `blood check` and `blood test` after edits.
- Add a resource with `youngblood generate scaffold NAME FIELD:TYPE...`, then edit the code that it writes. Keep the
  `// youngblood:` comments in `app.blood`, which mark where it adds lines.
- Each resource has a folder in `features/`, such as `features/books/` for the namespace `kitchen_sink.books`. Put what you
  write by hand for a feature there too.
- `apps/` is a workspace of its own, so run `blood check` there too after you change it. When you add, rename or remove a
  field in a resource's JSON, do the same in `apps/shared/<resource>.blood`.
- `has_accounts` in `app.blood` says whether people sign in. Without accounts, everyone can change every record, and only on this
  computer. `youngblood generate authentication` turns them on.
- With accounts, the model functions of a new resource take the user they act for, and every query includes them. Keep it that
  way, so that nobody can change another person's records, or read them unless `ANYONE_CAN_READ` is true.
- Static files go in `public/`: `public/game.js` is at `/game.js`. A route with the same address comes first. Everyone can read these files
  without signing in, so put nothing private there.
- For slow work, or work on a schedule, run `youngblood generate job NAME` and write it in `background/`. Queue it with
  `youngblood.jobs.enqueue`. A job can run twice, so make that harmless.
- Send email with `youngblood.mail.send`. In development it is written to the folder `mail` instead.
- Never edit a migration that has run. Add one with `youngblood generate migration NAME`.
- A new table needs a `youngblood.admin.Table` in its resource. A test fails until it has one, or is marked `is_hidden`.
- Say no to a person with `youngblood.invalid`, `missing`, `conflict` or `forbidden`. The framework turns those into a
  page, a JSON error or a tool error.

<!-- feature-map:start -->
## Feature Map

Read the feature maps before you change a feature. They say where it lives and what it touches.

```bash
pip install feature-map-cli
./bin/feature-map list
./bin/feature-map search <keyword>
./bin/feature-map <feature-name>
```

The maps are in `.features/*.yaml`. Update them in the same change as the code, then run `./bin/feature-map validate`
and `./bin/feature-map check`. `./bin/feature-map init` adds a skill for agents that explains how to write them.
<!-- feature-map:end -->
