# Games

An app can have pages that run WebAssembly and JavaScript, for a game, a 3D view or another interactive page. This guide starts with
a small game in Blood, and then adds such a page to an existing app.

After reading this guide, you will know:

- How to start an app with a game, and build it.
- Which file does what, and where to start with your own game.
- How to add an interactive page to an app that you have.
- What such a page can and cannot do.

## Start an app with a game

The build needs Clang with WebAssembly, and the program `wasm-ld`. On a Mac, run `brew install llvm lld`. On Debian or Ubuntu, run
`sudo apt install clang lld`. The Clang from Xcode cannot make WebAssembly.

```bash
youngblood new maze --wasm
cd maze
bin/build-game
youngblood serve
```

`bin/build-game` takes up to a minute the first time. It prints this when it succeeds:

```
ok: built game -> ../public/game.wasm
```

Open http://localhost:12080/game. The page shows a small game: a heart runs along the line of a heart monitor. Press space, the
up arrow or the screen to jump over the beats. The pulse rises as you go, and is your score. After a hit the line goes flat, and a
press starts the heart again. The game fills the window, without the header and the menu of the other pages.

If you did not run `bin/build-game`, the page says "The game is not built. Run bin/build-game in the folder of the app. Then load
this page again."

## The files

| File | What it does |
|---|---|
| `features/game/pages.blood` | The page. To change its address, change `PATH` |
| `features/game/resource.blood` | The menu entry, and who can open the page |
| `game/game.blood` | The game, in Blood: what moves, and how it looks |
| `game/browser.blood` | The functions that the browser calls |
| `public/game.js` | Loads the game, passes on each press, and draws with WebGL2 |
| `public/game.css` | The styles of the page. The other pages do not use it |
| `bin/build-game` | Compiles `game/` to `public/game.wasm` |

In each frame, `public/game.js` tells the game how much time has passed. The game returns a list of triangles, and `public/game.js`
draws them. To make a game of your own, start in `game/game.blood`:

- `Game` holds what the game remembers from one frame to the next.
- `Game.step` moves the game on.
- `Game.draw` returns the triangles.

## Change the game

1. Edit the files in `game/`.
2. Run `blood check` and `blood test` in the folder `game`. It is a package of its own.
3. Run `bin/build-game` in the app's folder.
4. Reload the page. You do not have to start the server again, because it reads `public/game.wasm` for each request.
5. Commit `public/game.wasm` together with the code.

```bash
git add game public/game.wasm
git commit -m "Raise the pulse faster"
```

[`youngblood deploy`](deploy.md) builds the app from Git and does not build the game. Without the file in Git, the deployed page
has no game.

## A page of your own

`--wasm` works only with `youngblood new`. In an app that you have, add a page and set `runs_wasm` on it. It works for any path, and
for more than one page. This example draws a line for each book, with JavaScript only.

1. Create `features/shelf/shelf.blood`:

```blood
/// A page that shows the books with a script of its own, public/shelf.js.
namespace bookshelf.shelf

pub fn resource() -> youngblood.Resource {
    youngblood.Resource {
        name: "shelf",
        menu: .Some(("Shelf", "/shelf")),
        pages: [youngblood.web.Page { action: "show", method: .Get, path: "/shelf", runs_wasm: true }],
    }
}

pub fn show(action: str) -> youngblood.web.Answer fails { youngblood.Refusal } {
    match action {
        "show" => .Page { status: 200, title: "Shelf", content: html"""
            <h1>Shelf</h1>
            <canvas id="shelf" width="700" height="300" role="img" aria-label="One line for each book"></canvas>
            <script type="module" src="/shelf.js"></script>
            """ },
        _ => fail youngblood.missing("There is nothing here."),
    }
}
```

2. Create `public/shelf.js`:

```js
const pen = document.getElementById("shelf").getContext("2d");

async function draw() {
  const answer = await fetch("/api/v1/books");
  const { books } = await answer.json();
  pen.clearRect(0, 0, 700, 300);
  pen.fillStyle = "#d42a25";
  books.forEach((book, i) => pen.fillRect(i * 30, 300 - book.title.length * 10, 24, 300));
}

const changes = new EventSource("/api/v1/changes");
changes.addEventListener("ready", draw);
changes.addEventListener("changed", draw);
```

3. In `app.blood`, add this line above `// youngblood:resources`:

```blood
            bookshelf.shelf.resource(),
```

4. Add this line above `// youngblood:show`:

```blood
            "shelf" => bookshelf.shelf.show(action)?,
```

5. Start the server again, and open `/shelf`. If you add a book in another window, the page draws a new line.

To write the work of the script in Blood, copy the folder `game` and the file `bin/build-game` from an app that you made with
`--wasm`. Its `public/game.js` shows how to load the result.

## What the page can do

- It runs WebAssembly and JavaScript from files in the folder [`public`](web-pages.md#files-in-the-folder-public).
- To give the page the whole window, answer with `.Other` and a document of your own, as `features/game/pages.blood` does. With
  `.Page`, it gets the header and the menu of the app.
- It can use web workers, and fonts, sound and video from `public`.
- It can call the [JSON API](api.md) as the person who is signed in. The browser sends the session cookie by itself.
- It can listen for changes at `/api/v1/changes`, as in the example.

These limits keep the page safe:

- Put scripts and styles in files. The browser refuses a `<script>` or `<style>` with its code in the page.
- Keep a copy of each library, such as Three.js, in `public`. The page loads nothing from other websites.
- The page does not [update by itself](web-pages.md#live-updates), because that would replace what the game draws in.

All other pages of the app keep [stricter rules](web-pages.md#what-the-browser-refuses).

## Let people play without an account

If the app has [accounts](accounts.md), a person has to sign in to open the page. To open it to everyone, add this line to the
`youngblood.Resource` of the page, in `features/game/resource.blood`:

```blood
        visitors_can_read: true,
```

Visitors can then play. They cannot save anything through the API, and `/api/v1/changes` refuses them.

## Save scores

Make a resource for the scores, and send each score to its API:

```bash
youngblood generate scaffold score points:number
```

```js
async function save(points) {
  const answer = await fetch("/api/v1/scores", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ points: Math.round(points) }),
  });
  if (!answer.ok) throw new Error((await answer.json()).detail);
}
```

The game runs in the player's browser, so a player can send any score. Refuse impossible scores in `check` in
`features/scores/scores.blood`.

## What has been tested

The game was built on Linux and opened in Chromium. We know of no test in Safari or Firefox, or on a phone.

## Next

- [Web pages](web-pages.md) explains pages, forms and the folder `public`.
- [JSON API](api.md) lists what a script can call.
- [Deploy](deploy.md) puts the app and its game on a server.
