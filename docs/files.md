# File uploads

A record can have a file, such as a picture or a PDF. This guide explains how to add one, who can open it, and where it is kept.

After reading this guide, you will know:

- How to add a file to a resource.
- Which files people can upload, and how large they can be.
- Who can open a file.
- How to upload from another program.
- What to back up.

## Add a file to a resource

A file belongs to the person who uploads it, so the app needs [accounts](accounts.md) first. If the app has none, run:

```bash
youngblood generate authentication
```

Then use the type `file`:

```bash
youngblood generate scaffold photo title:text image:file
youngblood serve
```

Sign in, and open http://localhost:12080/photos. The form has a field to choose an image. The list has a link that opens it.

Add `:optional` if a record can do without the file. The edit form then has the box "Remove the current file". If you choose no new
file when you edit a record, it keeps the one it has.

The [native apps](native-apps.md) show which records have a file. They cannot open or upload one.

## What people can upload

- PNG, JPEG, GIF and WebP images, PDFs, and plain text.
- Up to 10 MB for each file.

The app looks at the content to find the type. It does not trust the name, so it refuses a ZIP file with the name `photo.png`.
HTML and SVG count as plain text, because they can hold scripts.

The type `file` accepts all of these types. A field with the name `image` also takes a PDF.

If the app refuses a file, it shows a page with the reason, such as "Only PNG, JPEG, GIF and WebP images, PDFs and plain text can be
uploaded." The person then has to fill in the form again. A file above twice the limit gives only the words "Content Too Large".

To change the limit, set `max_file_bytes` in `app.blood`. This makes it 20 MB:

```blood
        youngblood.AppInfo {
            id: "bookshelf", name: "Bookshelf", about: "Made with Youngblood.", has_accounts: true,
            max_file_bytes: 20_971_520,
        }
```

The app keeps an upload in memory until it has arrived. With a higher limit, uploads need more memory.

## Who can open a file

Only the person who uploaded a file can open it. Another person gets the same answer as for a file that does not exist.

If everyone can [read the resource](accounts.md#let-everyone-read-a-resource), everyone can also open the files in its records,
and see their names. This stops when one of these happens:

- The owner takes the file out of the record.
- The owner deletes the record.
- You set `ANYONE_CAN_READ` to `false` again.

A file that is in no record stays private. In a resource from an older version of the tool, files stay private until you add this
line below `visitors_can_read` in its `resource.blood`:

```blood
        visitors_can_open_files: ANYONE_CAN_READ,
```

An image opens in the browser. The browser downloads each other file, so that it cannot act as a page of the app. An
[admin](admin.md) can see the name and size of a file and delete it, but cannot open it.

For pictures that are part of the app itself, use [the folder `public`](web-pages.md#files-in-the-folder-public).

## Upload from another program

Upload the file first. Then put its id in a record. The program needs [an access token](api.md):

```bash
curl -H "Authorization: Bearer $TOKEN" --data-binary @cover.png \
  "http://localhost:12080/api/v1/files?name=cover.png"
```

```json
{"id":2,"name":"cover.png","media_type":"image/png","size":70,"created_at":1798380981}
```

```bash
curl -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"title":"Cover","image_id":2}' http://localhost:12080/api/v1/photos
```

`GET /api/v1/files/2` gives the name, type and size, and `GET /api/v1/files/2/content` gives the file itself. A file above the limit
gets the status 413.

## A form of your own

A scaffold writes these parts for you. In a [page of your own](web-pages.md#add-a-page-of-your-own), a form with a file needs all
of them:

1. Set `takes_files: true` on the `Page` that receives the form.
2. Add `enctype="multipart/form-data"` to the `<form>`.
3. Make the input with `youngblood.web.file_input("Image", "image_id", current, true)`. The third argument is the id of the file
   that the record has now, or `.None`. The last one says if a file is required.
4. Read the id with `youngblood.web.file_field(req, "image_id", "Image")`.
5. Call `youngblood.files.check(viewer, id)` before you store the id. It refuses the file of another person.
6. Make a link with `youngblood.web.file_link("Image", id)`.

In the table, the column must refer to the table `files`, as in `image_id INTEGER REFERENCES files(id)`. The app uses this to see
which files are in use.

## Where the files are

The database has the name, type and owner of each file. The content is in a folder:

| Database | Folder |
|---|---|
| SQLite | Next to the database file, such as `bookshelf.db-files` |
| PostgreSQL or MySQL | `bookshelf-files` in the folder that the app starts in |

`BOOKSHELF_FILES` names another folder. Git ignores the normal folders. Only the user that runs the app can read the content.

Back up the folder and the database together. You need both to restore the files. On a server, [`youngblood backup
setup`](backups.md) does this for an app with SQLite.

The app removes files that no record holds, after they are a day old. It looks for them when it starts and after every 20th upload.

## Keep the content somewhere else

To keep the content in another place, such as an object store, write a layer for `youngblood.files.Storage`. It has four
functions: `save`, `load`, `keys` and `remove`. [`lib/files/storage.blood`](../lib/files/storage.blood) describes them, and has
the layer for a folder.

Then change the line `youngblood.run(settings)` in `main.blood`. Here `MyStorage` is your layer:

```blood
                provide { MyStorage } { youngblood.run_with_storage(settings) }
```

Youngblood has no ready-made layer for a cloud service.

## Next

- [Accounts](accounts.md) explains who owns a record.
- [JSON API](api.md) explains tokens and errors.
- [Deploy](deploy.md) says where the files are on a server.
