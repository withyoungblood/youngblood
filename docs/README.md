# Youngblood guides

These guides explain how to build an app with Youngblood, and how each part works. If you are new, start with
[Getting started](getting-started.md). It builds a small app from start to finish. After that, read the guides in any order.

Most examples use the app from that tutorial, `bookshelf`. Run the commands in the app's folder.

## Start here

| Guide | What it covers |
|---|---|
| [Getting started](getting-started.md) | Install Youngblood, and build an app with books, loans and accounts |

## Data

| Guide | What it covers |
|---|---|
| [Resources](resources.md) | Scaffolds, field types, the code that you get, and how to change a table |
| [Databases](databases.md) | SQLite, PostgreSQL and MySQL, and the settings in `config/database.yml` |
| [File uploads](files.md) | Fields that hold a picture or a document, who can open it, and where it is kept |
| [Console](console.md) | Find and change records from the terminal or a script |

## Pages and people

| Guide | What it covers |
|---|---|
| [Web pages](web-pages.md) | Pages and forms, the folder `public`, and pages that update by themselves |
| [Accounts](accounts.md) | Sign-up and sign-in, who owns a record, and who can read it |
| [Admin](admin.md) | The admin site, its log, and its own login |
| [Games](games.md) | Pages that run WebAssembly and JavaScript |

## Other clients

| Guide | What it covers |
|---|---|
| [JSON API](api.md) | Requests, tokens, errors, live changes, and use from another website |
| [AI assistants](mcp.md) | The MCP server, how to connect an assistant, and what it can do |
| [Native apps](native-apps.md) | What the iPhone, Android and Mac apps share, and how they get your resources |
| [iPhone app](iphone.md) | Build it, and run it in the simulator or on your phone |
| [Android app](android.md) | Build it, and run it in the emulator or on your phone |
| [Mac app](mac.md) | Build it, and open it on your Mac |
| [A native view of your own](native-views.md) | Show a map or another view that you write in SwiftUI or Jetpack Compose |

## Background work

| Guide | What it covers |
|---|---|
| [Background jobs](jobs.md) | Work that runs after a request or on a schedule |
| [Email](email.md) | Send email, and read it in a folder during development |

## Coding agents

| Guide | What it covers |
|---|---|
| [Whiteboard](whiteboard.md) | Draw the app together with a coding agent before you build it |
| [Coding agents](coding-agents.md) | The instructions, skills and feature maps that each app has for them |

## Going online

| Guide | What it covers |
|---|---|
| [Deploy an app](deploy.md) | Put the app on a Linux server with `youngblood deploy` |
| [Back up an app](backups.md) | Copy an SQLite database and uploaded files to a bucket all the time, and get them back |
| [Security](security.md) | What Youngblood protects, and what it does not |
| [Settings](settings.md) | All environment variables that an app reads |

## Reference

| Page | What it covers |
|---|---|
| [Commands](commands.md) | Each `youngblood` command and its options, with examples |
| [Tests](testing.md) | The tests that an app starts with, and how to add your own |
| [Doctor](doctor.md) | Find out why something does not work |
| [Update Youngblood and an app](updating.md) | Get a new version of the command, the library and other packages |
| [What is supported](supported.md) | Computers, phones and databases, and the known limits |
