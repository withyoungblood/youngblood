---
name: youngblood
description: Build and change this Youngblood app with the youngblood command. Use it to make what is drawn on the whiteboard, as in "now make this", "build it" or "build what's on the whiteboard", and to add things, pages and jobs to the app. Use it also for a game, 3D, Three.js, WebGL, a canvas element, WebAssembly or another interactive page. To draw boxes for an idea, use youngblood-whiteboard.
---

# Youngblood

`youngblood --help` lists every command. `AGENTS.md` has the rules for this app's code. `youngblood update` replaces this
file, so write your own instructions in `AGENTS.md`.

## When something fails

Run `youngblood doctor` first, before you look for the reason in the code. It checks the tools and the app's setup, changes nothing,
and shows the command that corrects each problem. Lines that start with `failed` need correcting, and those with `optional` don't.
Ask the person before you install a program. `blood check` finds the mistakes in the code.

## Build what is on the whiteboard

The whiteboard is a drawing of the app in `whiteboard.html`, which the person and you change together. The skill
`youngblood-whiteboard` says how to draw on it. When the person says that the drawing is right and asks you to make it:

1. Read `whiteboard.html` again. The boxes, fields and arrows are all in it, so you don't need a picture. The positions show how
   the person grouped things. If the person changed something while asking, change the drawing first.
2. The boxes without a feature map in `.features/` are what is new. For a box that has one, compare it with the map and the code.
   If a box can mean very different things, ask before you build it.
   A new app has no accounts, and everyone can read and change everything. If people should sign in, have records of their own
   or upload files, run `youngblood generate authentication` before you generate the things on the whiteboard.
3. Decide what each new box is. A thing to keep becomes `youngblood generate scaffold`, in the singular. Work that happens later or
   on a schedule becomes `youngblood generate job`. A page or a rule belongs in a resource that it uses.
4. Generate the things that arrows point at first, one at a time. An arrow is usually a `reference` field, named after the other
   thing in the singular. `--dry-run` shows what a command would write, but it can only refer to what is already generated.
   For books and loans, where a loan has an arrow to a book:

   ```bash
   youngblood generate scaffold book title:text
   youngblood generate scaffold loan borrower:text due:time:optional book:reference
   ```

   Field names are lower-case words joined by underscores, so "kind of animal" becomes `kind`. If the command refuses a name,
   choose a longer one and give the box and the arrows to it the same `id`.
5. Write by hand what the generator can't. Each thing gets a list with a form, and a page for one record that shows only its own
   fields. To show the records that belong to it too, such as a book's loans at `/books/{id}`, write a function that finds them in
   `loans.blood`, and use it for the action `show` in the `pages.blood` of books. A page with a new path also needs a
   `youngblood.web.Page` in the list at the top of that file.
6. The generator writes a feature map for each thing, which takes away the "Not built yet" mark. Add what you wrote by hand
   to the maps, and write one for a box that has none, with the box's `id` as `feature_name`.
7. Run `blood check` and `blood test`. Then start the app with `youngblood serve` and try what the drawing describes, with a
   database of its own so that the person's records stay as they are. `README.md` lists the settings for that.
8. Tell the person what you built, what you left out and what works differently from the drawing.

## Build a game or another interactive page

`youngblood new NAME --wasm` makes a new app with a small game: its page in `features/game/`, Blood code in `game/` that
`bin/build-game` compiles to `public/game.wasm`, and `public/game.js`, which runs it in the browser. In an app that exists, add
these by hand. For a game in JavaScript alone, leave out `game/`.

- Set `runs_wasm` on each page that needs it, at any path:
  `youngblood.web.Page { action: "play", method: .Get, path: "/play", runs_wasm: true }`. Other pages can't run WebAssembly.
- Files in `public/` are served from the root, so `public/game.js` is `/game.js`. Anyone can read them without signing in.
  Load it in the page with `<script src="/game.js" type="module"></script>`.
- To give the game the whole window, answer with `.Other { response: http.Response.html(200, html"...") }` and a whole document
  that links a stylesheet in `public/`. With `.Page`, the page gets the header and the menu of the app.
- The browser refuses inline scripts and styles, CDNs and other sites, so put libraries such as Three.js in `public/`.
- Commit `public/game.wasm` after each `bin/build-game`, because a deploy builds from Git and doesn't compile the game.

The game uses the JSON API under `/api/v1`, and the browser sends the session cookie and the `Origin` header that changes need.
`/api/v1/docs` lists the endpoints. After `youngblood generate scaffold score points:number`, this saves a score and hears of others:

```js
async function save(points) {
  const answer = await fetch("/api/v1/scores", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ points: Math.round(points) }), // number fields take whole numbers
  });
  if (!answer.ok) throw new Error((await answer.json()).detail); // 401 if they aren't signed in
}
async function load() {
  const answer = await fetch("/api/v1/scores");
  if (answer.ok) showScores((await answer.json()).scores); // your own function
}
load(); // visitors who may read the scores get no live updates
const changes = new EventSource("/api/v1/changes");
changes.addEventListener("ready", load); // also after it reconnects
changes.addEventListener("changed", (e) => { if (JSON.parse(e.data).resource === "scores") load(); });
changes.addEventListener("signed_out", () => changes.close());
```

- With accounts, `/api/v1/me` has the `id`, `name` and `email` of who is signed in, or answers 401. People see only their own
  scores until you set `ANYONE_CAN_READ` in `scores.blood`. The list is newest first and has no names, so add those for a leaderboard.
- Visitors can open the page only if its resource has `visitors_can_read: true`. They can't save a score or hear of changes.
- To change a record, send `PATCH` with the fields that change. Add the `updated_at` that you read to get a 412 if it changed since.
- Players can send any score, because the game runs in their browser. Refuse impossible ones in `check` in `scores.blood`.
  If a score has to be right, send the moves and work it out on the server.

## Look at the data

`youngblood console 'books.where(author: "George Eliot")' --json` reads and changes the app's database, one line at a time.
`tables` and `books.columns` show what there is, and `--sandbox` undoes the change afterwards. The app has to have been started
once with `youngblood serve`. `youngblood console --help` has the rest.
