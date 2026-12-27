# Draw the app first

The whiteboard is a drawing of your app, with a box for each part and arrows between them. You change it in the browser, and a
coding agent changes the same drawing in a file.

After reading this guide, you will know:

- How to open and stop the whiteboard.
- How to draw boxes and arrows.
- How a coding agent edits `whiteboard.html`.
- How to build what is drawn.

## Open the whiteboard

Run this in the app's folder:

```bash
youngblood whiteboard
```

```
Created whiteboard.html from the feature maps.
The whiteboard is at http://localhost:12520
To draw without the browser, edit whiteboard.html. The comment at the top of the file tells you how.
To stop the whiteboard, run youngblood whiteboard stop.
```

The command opens the page in your browser. Each app has a port of its own, from 12100 to 12899.

The first time, the whiteboard shows a box for each [feature map](coding-agents.md#feature-maps) in the app. A new app has only
the map of the app itself, so its whiteboard is empty.

The whiteboard answers only on your own computer. If you work on another computer, forward its port to yours.

## Draw boxes and arrows

| To do this | Do this |
|---|---|
| Add a box | Double-click an empty place, or select "Add box" |
| Change a box | Double-click the box |
| Move a box | Drag it |
| Connect two boxes | Drag from the dot on one box to the other. Double-click the arrow to add words to it |
| Delete a box or an arrow | Select it, and press Delete |
| Undo | Press Ctrl-Z, or Cmd-Z on a Mac |
| Arrange all boxes | Select "Tidy up" |

In a box's text, start a line with `-` for a list. Start it with `1.` for steps.

A box with a dashed edge and the words "Not built yet" has no feature map. The part does not exist in the app yet. When you add a
feature later, a button such as "Add 1 feature map" puts its box on the whiteboard.

The page saves each change immediately in `whiteboard.html`. Commit the file if you want to keep the drawing.

## How an agent edits the drawing

A coding agent does not need the browser. It edits `whiteboard.html`, and the page shows each edit at once. The file is HTML
with a few rules, which the comment at its top explains:

- A `<section>` is a box. Its `id` is the name of the feature.
- An `<a>` in a box is an arrow to the box with that `id`.
- A new box can go at the end of the file.
- A box without a position gets a free place from the page.

You can do the same in a terminal. This adds a box for loans, with an arrow to books:

```bash
cat >> whiteboard.html <<'END'
  <section id="loans">
    <h2>Loans</h2>
    <p>A book's page lists its loans.</p>
    <ul>
      <li>borrower: text</li>
      <li>due: time, optional</li>
    </ul>
    <a href="#books">is for</a>
  </section>
END
```

You and the agent can draw at the same time. If the file changed before the page saves, the page makes your change again in the
new version. An agent must read the file again before it edits a box, and change only the lines that it needs.

## Build what is drawn

New apps have two [skills](coding-agents.md#the-two-skills) for coding agents, so you can use usual words:

1. Describe your idea. The agent opens the whiteboard and draws it.
2. Correct the drawing, in the browser or in words.
3. Say "now make this". The agent builds the boxes that have no feature map yet.

The whiteboard does not generate code by itself. Without an agent, run [`youngblood generate`](resources.md) for each box.

## Stop the whiteboard

```bash
youngblood whiteboard stop
```

```
Stopped the whiteboard. The drawing is in whiteboard.html.
```

The whiteboard runs in the background. It also stops by itself half an hour after you close the page.

## Next

- [Coding agents](coding-agents.md): what an agent finds in a new app.
- [Resources](resources.md): generate the things on the whiteboard.
