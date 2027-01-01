# Trying the kitchen sink by hand

This app has every field type that Youngblood can generate, and an overview page written by hand. Run these from the
root of Youngblood's repository, not from this folder, so that the app uses the library you have there:

```bash
bin/kitchen-sink check           # tests every part, on a database of its own
bin/kitchen-sink start           # serves it with sample data at http://localhost:12080
bin/kitchen-sink start --fresh   # the same, after deleting what was added earlier

# While start runs in another terminal, these build an app with the code in clients/ and open it:
bin/kitchen-sink mac             # on a Mac with Apple silicon, macOS 15 and Xcode Command Line Tools 16.3
bin/kitchen-sink iphone          # in the simulator, on a Mac with Xcode
bin/kitchen-sink android         # in an emulator or on a phone with USB debugging, with the Android SDK in ANDROID_HOME
```

`start` prints the accounts to use. Ada has the sample data, and Grace has nothing yet.
The admin gets a new password each time. The rest of this page is for what a script can't judge: how things look and feel.

## Browser

Sign in as Ada at http://localhost:12080.

1. Open **Items**. The item with markup in its title shows the markup as text, and the long title wraps. Search for
   `Turin`, then clear the search. Use **Next** and **Previous** to walk the pages.
2. Edit **Weekend in Turin**. All 11 fields are filled in. Save, open it again, and see that nothing changed.
3. Add an item with only the required fields. Then try one that ends before it starts, and see that the form keeps what
   you typed.
4. Open **Photos**, add a picture of your own, replace it, and open it from the photo's page. Try a file that isn't a picture, a
   PDF or plain text.
5. Open **Readings**, whose records have no name of their own, and **Overview**, which is written by hand. Press its button
   to add readings, which a background job does within a few seconds.
6. Make the window as narrow as a phone, switch the computer to dark mode, and fill in a form with the keyboard only.
7. Open **Items** in two windows next to each other. Add one in the first, and see it appear in the second. Type something in
   the second window's form first, and see that it stays.
8. In **Overview**, press **Email me this**. `start` prints the folder where the app writes its mail, because it sends
   nothing. Then create an account of your own, sign out, choose **Forgot your password?**, and open the link in that mail.
9. Sign in as Ada in a private window too. Choose **Sessions** next to the name in the first window, end the other session, and
   see that the private window asks you to sign in when you open its next page.
10. Sign out. **Articles** is still there, because visitors can read it, and nothing on it can be changed. If you added
    a picture to an article first, it opens too, and one in **Photos** doesn't. Then sign in as Grace. None of Ada's other
    records are there, and Ada's article has no Edit button.

## Phone browser

The app only accepts connections from the computer it runs on, so use a simulator there. In the iPhone simulator, open
http://localhost:12080 in Safari. For the Android emulator, run `adb reverse tcp:12080 tcp:12080` first, and then open
the same address in Chrome. Check the date pickers, the number keyboard, and that the page doesn't zoom or scroll sideways.

## Mac app

Run `bin/kitchen-sink mac`. After a change to the code, quit the app and run it again.

1. Sign in as Ada. Quit the app and open it again, and see that you are still signed in.
2. Open **Weekend in Turin**, edit it, and save without changing anything. Then change every field, and compare the result
   with the browser.
3. Pick a start time in the calendar, with the mouse and then with the arrow keys, Page Up, Page Down and Enter.
4. Use the app without the mouse: up and down to choose a record, Command-N for a new one, Command-E to edit, Command-S to
   save, Command-Backspace to delete, Command-R to load again, Command-1 to Command-9 for the resources, and Escape to go
   back. New, Save and Delete aren't in the menu bar yet.
5. Change something in a form, and close the window. It asks first and stays open.
6. Change an item in the browser with the app next to it, and see the change in the app within about a second.
7. Open **Photos**. The app says which ones have a file, and leaves opening and changing files to the browser.
8. Stop the server and try to save. The app says what went wrong and keeps what you typed.
9. Sign out and in as Grace. None of Ada's records are there.

## iPhone and Android apps

Run `bin/kitchen-sink iphone` or `bin/kitchen-sink android`. The example in this folder has no real server, so an iPhone of
your own can't use it, only the simulator. An Android phone can, over the USB cable.

1. Sign in as Ada. Close the app completely and open it again, and see that you are still signed in.
2. Look at the resources at the bottom, and at the rest of them behind **More**. Open **Weekend in Turin**, which has
   a rating. On both phones, **Stars** below the fields shows the same rating.
3. Edit **Weekend in Turin**. Every field gets the right keyboard, and the field you type in stays above it. The long
   description scrolls, and the dates open the phone's own calendar and clock.
4. Go back with a swipe from the left edge, or with Android's Back button. With changes in the form, the app asks first.
5. Change an item in the browser, and see the change in the app within a few seconds. Then do it again with the app in the
   background, and open the app.
6. Try larger text in the phone's settings. Turn an Android phone on its side; the iPhone app stays upright.
7. Open **Photos**. The app says which ones have a file, and leaves opening and changing files to the browser.
8. Stop the server and try to save. The app says what went wrong and keeps what you typed.
9. Sign out and in as Grace. None of Ada's records are there.

## JSON API

Open http://localhost:12080/api/v1/docs while signed in, and send a request from the page. From a terminal:

```bash
curl -s http://localhost:12080/api/v1/sessions -H 'Content-Type: application/json' \
  -d '{"email":"ada@example.com","password":"kitchen sink password"}'
curl -s http://localhost:12080/api/v1/items -H 'Authorization: Bearer TOKEN'
```

## Assistant

Create a token at http://localhost:12080/connect, and run one of the commands that the page shows, for Claude Code, Codex or Grok Build. Then ask:

- "What is coming up in my kitchen sink?"
- "Add a hammer to my tools, starting tomorrow." It has to look up the category first.
- "Find my items about Turin." It can search for them without reading the whole list.
- "Remove the rating from Weekend in Turin."
- "Rate it 9." The app refuses, and the assistant should say that ratings go from 1 to 5.

Look at the result in the browser, then revoke the token and ask again.

## Admin

Sign in at http://localhost:12080/admin with the printed password. Search the items, change one, and find the change on
the first page. Delete a category, and read the warning about what goes with it. Turn Grace off under **Users**, and see
that Grace can't sign in.

## Console

The example keeps its database in another folder, so say where it is. In the top folder of your clone, run
`KITCHEN_SINK_DB=build/kitchen_sink/kitchen_sink.db build/kitchen_sink/kitchen_sink console --sandbox`, and type `help`. Press the up arrow for an earlier
line, and Tab to complete a table's name.

## When you find a problem

Write a check that fails because of it in `examples/kitchen_sink_checks/checks.py`, and then fix it.
