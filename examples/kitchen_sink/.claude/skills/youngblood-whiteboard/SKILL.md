---
name: youngblood-whiteboard
description: "Draw on this app's whiteboard, a page in the browser that shows each box as you add it. Use it first, before you read any files, when someone says whiteboard, board, draw, sketch, diagram, map out, lay out, mock up, wireframe, brainstorm, flow or \"show me\", and when they describe an idea for an app or a feature without naming a tool, as in \"I have an idea for an app\", \"it should have\" or \"what if people could\"."
---

# Draw on the whiteboard

Draw first and ask afterwards. Someone is watching the whiteboard, so make this your first command, with the things that they
named. It opens the whiteboard and adds the boxes, and you don't need to read or check anything before it:

```bash
youngblood whiteboard && cat >> whiteboard.html <<'END'
  <section id="books">
    <h2>Books</h2>
    <ul>
      <li>title: text</li>
    </ul>
  </section>
  <section id="loans">
    <h2>Loans</h2>
    <p>A book's page lists its loans, newest first.</p>
    <ul>
      <li>borrower: text</li>
      <li>due: time, optional</li>
    </ul>
    <a href="#books">is for</a>
  </section>
END
```

If they haven't described anything yet, run only `youngblood whiteboard`. Then tell them in a sentence or two what you drew,
give the address that the command printed, and ask what is unclear, such as which fields can be empty. As they go on talking,
add to the drawing in small steps with `cat >> whiteboard.html` alone, one command for each new thought. `youngblood whiteboard`
opens another tab in their browser each time.

## Boxes and arrows

- A `<section>` is a box. Its `id` is the feature's name in lower case with underscores, and the plural for a thing that the
  app keeps. `owners`, `users` and `files` are taken, so use a longer one such as `pet_owners`. The heading can still say Owners.
- An `<a>` is an arrow to the box with that `id`, with a few words on it or none. Draw it from the thing that belongs to the
  other: from loans to books, since each loan is of one book.
- Use `<ul>` for fields and `<ol>` for the steps that a person goes through. The types are `text`, `longtext`, `number`,
  `flag` (yes or no), `time` (a date with a time, also for a date alone) and `file`. An arrow stands for a reference, so
  don't list that as a field.
- Put what a page should show or do in a `<p>`. Keep boxes short, and draw only what the person described.
- Leave out positions, and the page finds a place for each box. To place one, use `style="left: 430px; top: 80px"`. A box is
  260 pixels wide, and columns that are 430 pixels apart leave room for the arrows.

## Change what is there

The person can move and edit boxes too, and the page saves that in the same file. To change a box, read `whiteboard.html` and
replace only the lines that you change. Writing the whole file from memory would undo what the person did.

`youngblood whiteboard stop` stops the whiteboard when the person is done with it, and the drawing stays in the file.
`whiteboard.html` belongs in git with the code. If you run on another computer than the person, they have to forward the
whiteboard's port to open it.

When they ask you to make what is drawn, as in "now make this", follow the skill `youngblood`.
