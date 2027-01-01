"""Tests every part of the kitchen sink the way its users reach it. To add one, write a function that takes the app
and put it in CHECKS. They run in order and share one database, so each one makes the records that it changes."""
import json
import re
import sqlite3
import time
import traceback
import urllib.request

import seed
from client import Api, Assistant, Browser, Client, Events, File, Refused, ToolError, tool_answer

OTHER_SITE = "http://localhost:5173"  # bin/kitchen-sink lets its pages use the API
START = 1_790_000_040
SMALL_ITEM = {"title": "Small", "description": "Only what is required", "quantity": 1, "starts_at": START}
OPTIONAL = {"subtitle": "", "notes": "", "rating": None, "ends_at": None, "person_id": None}


def refused(status, action):
    """Runs `action`, which the app should refuse with `status`. Returns the reason that it gave."""
    try:
        action()
    except Refused as e:
        assert e.status == status, f"expected {status}, got {e}"
        return e.detail
    raise AssertionError(f"expected {status}, but it was accepted")


def without_stamp(record):
    """The record without `updated_at`, which every save changes."""
    return {name: value for name, value in record.items() if name != "updated_at"}


def equal(found, expected):
    assert found == expected, f"expected {expected!r}, got {found!r}"


def ada(app):
    return Api(app.url).sign_in(seed.EMAIL, seed.PASSWORD)


def browser_of(app, email=seed.EMAIL):
    browser = Browser(app.url)
    browser.open("/sign-in")
    browser.submit("/sign-in", email=email, password=seed.PASSWORD)
    equal((browser.status, browser.path), (200, "/"))
    return browser


def token_of(app, browser):
    browser.open("/connect")
    browser.submit("/connect/tokens", name="Check")
    html = browser.html
    assert "figcaption>Claude Code" in html
    assert "figcaption>Codex" in html
    assert "figcaption>Grok Build" in html
    assert "claude mcp add --transport http kitchen_sink" in html
    assert "codex mcp add kitchen_sink --url" in html
    assert "grok mcp add --transport http kitchen_sink" in html
    return re.search(r"<figcaption>Token</figcaption><pre[^>]*>(\S+)</pre>", html).group(1)


def first_category(api):
    return api.call("GET", "/categories")["categories"][0]["id"]


def sample_data(app):
    seed.add(app.url)
    seed.add(app.url)  # the second time changes nothing
    api = ada(app)
    equal(len(api.call("GET", "/items")["items"]), 51)
    equal(len(api.call("GET", "/readings")["readings"]), 3)


def pages_open(app):
    browser = browser_of(app)
    menu = browser.page.links
    for name in ("Categories", "People", "Items", "Readings", "Photos", "Articles", "Overview"):
        browser.open(menu[name])
        equal(browser.status, 200)
        assert name in browser.page.text
    browser.open("/nothing-here")
    equal(browser.status, 404)


def static_files(app):
    with urllib.request.urlopen(app.url + "/robots.txt") as answer:
        assert answer.read().startswith(b"User-agent: *")
        equal((answer.headers["Content-Type"], answer.headers["Cache-Control"]), ("text/plain; charset=utf-8", "no-cache"))


def forms(app):
    browser = browser_of(app)
    api = ada(app)
    browser.open("/categories")
    browser.submit("/categories", name="Made in a form")
    category = browser.page.links["Made in a form"].split("/")[2]
    browser.open("/people")
    browser.submit("/people", name="Form Person", email="")
    person = browser.page.links["Form Person"].split("/")[2]

    values = {"title": "Typed <i>item</i>", "subtitle": "  spaces  ", "description": "\nLine one\nLine & two", "notes": "n", "quantity": 7, "rating": 4,
              "is_featured": 1, "starts_at": "2026-09-21T14:14", "ends_at": "2026-09-21T14:14:30", "category_id": category, "person_id": person}
    browser.open("/items")
    browser.submit("/items", **values)
    equal((browser.status, browser.path), (200, "/items"))
    browser.open("/items?q=Typed")
    assert "<i>item</i>" not in browser.html, "markup in a title was not escaped"
    path = browser.page.links["Typed <i>item</i>"]
    browser.open(path)
    assert "Line one\nLine & two" in browser.page.text and "Made in a form" in browser.page.text
    edit = browser.page.links["Edit"]
    saved = api.call("GET", path)
    equal((saved["subtitle"], saved["description"], saved["quantity"], saved["rating"], saved["is_featured"]), ("spaces", "Line one\nLine & two", 7, 4, True))
    equal((saved["starts_at"], saved["ends_at"], saved["category_id"], saved["person_id"]), (START, START + 30, int(category), int(person)))

    # Saving the form as it is changes nothing, and emptying it clears what is optional.
    browser.open(edit)
    browser.submit(path)
    equal(without_stamp(api.call("GET", path)), without_stamp(saved))
    browser.open(edit)
    browser.submit(path, subtitle="", notes="", rating="", ends_at="", person_id="", is_featured=0)
    equal(without_stamp(api.call("GET", path)), {**without_stamp(saved), **OPTIONAL, "is_featured": False})

    # A form that was opened before another change is refused.
    browser.open(edit)
    api.call("PATCH", path, {"quantity": 8})
    browser.submit(path, notes="kept", quantity=9)
    equal(browser.status, 422)
    assert "was changed after you opened it" in browser.page.text
    equal((browser.page.forms[path]["notes"], api.call("GET", path)["quantity"]), ("kept", 8))

    # A refused form shows why, and keeps what was typed.
    for wrong, reason in (({"title": " "}, "Enter a title."), ({"quantity": "many"}, "whole number"), ({"rating": 9}, "from 1 to 5"),
                          ({"ends_at": "2020-01-01T00:00"}, "before it starts"), ({"title": "x" * 201}, "up to 200")):
        browser.open(edit)
        browser.submit(path, notes="kept", **wrong)
        equal(browser.status, 422)
        assert reason in browser.page.text, f"no reason was given for {wrong}"
        if "quantity" not in wrong:  # text in a number field gets a plain page, which browsers never cause
            equal(browser.page.forms[path]["notes"], "kept")

    browser.open(edit)
    browser.submit(path + "/delete")
    equal(browser.path, "/items")
    refused(404, lambda: api.call("GET", path))


def record_without_a_name(app):
    browser = browser_of(app)
    api = ada(app)
    item = api.call("GET", "/items")["items"][0]["id"]
    browser.open("/readings")
    browser.submit("/readings", value=-5, taken_at="2026-09-21T14:14", item_id=item)
    newest = api.call("GET", "/readings")["readings"][0]
    equal((newest["value"], newest["taken_at"], newest["item_id"]), (-5, START, item))
    assert f'"/readings/{newest["id"]}"' in browser.html
    api.call("DELETE", f"/readings/{newest['id']}")


def list_search_and_pages(app):
    browser = browser_of(app)
    browser.open("/items")
    equal(browser.status, 200)
    assert 'name="q"' in browser.html
    assert "Next" in browser.page.links
    assert "Previous" not in browser.page.links
    next_path = browser.page.links["Next"]
    assert "page=2" in next_path
    browser.open(next_path)
    equal(browser.status, 200)
    assert "Previous" in browser.page.links
    assert "Weekend in Turin" in browser.page.links

    browser.open("/items?page=0")
    equal(browser.status, 200)
    assert "Next" in browser.page.links
    browser.open("/items?page=abc")
    equal(browser.status, 200)
    browser.open("/items?page=999")
    equal(browser.status, 200)
    assert "Previous" in browser.page.links
    assert "Next" not in browser.page.links

    browser.open("/items?q=Turin")
    equal(browser.status, 200)
    assert "Weekend in Turin" in browser.page.links
    assert "Claw hammer" not in browser.page.links
    assert 'value="Turin"' in browser.html
    browser.open("/items?q=zzzznotfound")
    equal(browser.status, 200)
    assert "No matches" in browser.page.text

    other = browser_of(app, seed.OTHER_EMAIL)
    other.open("/items?q=Turin")
    equal(other.status, 200)
    assert "Weekend in Turin" not in other.page.links
    assert "No matches" in other.page.text

    browser.open("/readings")
    equal(browser.status, 200)
    assert 'name="q"' not in browser.html


def pages_are_guarded(app):
    stranger = Browser(app.url)
    stranger.open("/items")
    equal(stranger.path, "/sign-in")
    stranger.submit("/sign-in", email=seed.EMAIL, password="not the password")
    equal(stranger.status, 401)

    browser = browser_of(app)
    browser.open("/categories", {"name": "From elsewhere"}, origin="https://elsewhere.example")
    equal(browser.status, 403)
    grace = browser_of(app, seed.OTHER_EMAIL)
    item = ada(app).call("GET", "/items")["items"][0]["id"]
    for path in (f"/items/{item}", f"/items/{item}/edit"):
        grace.open(path)
        equal(grace.status, 404)
    grace.open("/")
    grace.submit("/sign-out")
    grace.open("/items")
    equal(grace.path, "/sign-in")


def api_accounts(app):
    api = Api(app.url)
    about = api.call("GET", "/app")
    equal((about["id"], about["open_sign_up"]), ("kitchen_sink", True))
    account = {"name": "Phone Person", "email": "phone@example.com", "password": seed.PASSWORD}
    refused(422, lambda: api.call("POST", "/users", {**account, "password": "short"}))
    api.token = api.call("POST", "/users", account)["token"]
    equal(api.call("GET", "/me")["name"], "Phone Person")
    refused(409, lambda: Api(app.url).call("POST", "/users", account))
    api.call("DELETE", "/session")
    refused(401, lambda: api.call("GET", "/me"))
    api.sign_in(account["email"], seed.PASSWORD)


def api_records(app):
    api = ada(app)
    equal(api.call("GET", "/me")["email"], seed.EMAIL)
    category = first_category(api)
    small = api.call("POST", "/items", {**SMALL_ITEM, "category_id": category})
    equal(small, {**SMALL_ITEM, **OPTIONAL, "is_featured": False, "category_id": category, "id": small["id"], "updated_at": small["updated_at"]})
    path = f"/items/{small['id']}"
    person = api.call("GET", "/people")["people"][0]["id"]
    full = {"subtitle": "s", "notes": "n", "rating": 1, "ends_at": START, "person_id": person}
    seen = small.pop("updated_at")
    for sent, expected in ((full, {**small, **full}), ({}, {**small, **full}), (OPTIONAL, small)):
        changed = api.call("PATCH", path, {**sent, "updated_at": seen})
        assert changed["updated_at"] > seen
        refused(412, lambda: api.call("PATCH", path, {"title": "From an older copy", "updated_at": seen}))
        seen = changed.pop("updated_at")
        equal(changed, expected)
    api.call("PATCH", path, {})  # without it, the change is made whatever happened since
    small = api.call("GET", path)
    assert small in api.call("GET", "/items")["items"]
    api.call("DELETE", path)
    refused(404, lambda: api.call("DELETE", path))


def api_refusals(app):
    api = ada(app)
    item = {**SMALL_ITEM, "category_id": first_category(api)}
    refused(401, lambda: Api(app.url).call("GET", "/items"))
    refused(401, lambda: Api(app.url, "wrong").call("GET", "/items"))
    refused(404, lambda: api.call("GET", "/nothing-here"))
    for wrong in ({"title": ""}, {"title": None}, {"quantity": "1"}, {"category_id": 999_999}, {"person_id": 999_999}, {"surprise": 1}):
        refused(422, lambda: api.call("POST", "/items", {**item, **wrong}))
    for name in SMALL_ITEM:
        refused(422, lambda: api.call("POST", "/items", {k: v for k, v in item.items() if k != name}))
    assert "from 1 to 5" in refused(422, lambda: api.call("POST", "/items", {**item, "rating": 6}))
    assert "before it starts" in refused(422, lambda: api.call("POST", "/items", {**item, "ends_at": START - 1}))

    first = api.call("GET", "/items")["items"][0]
    for name in ("title", "quantity", "starts_at", "category_id", "is_featured"):
        assert name in refused(422, lambda: api.call("PATCH", f"/items/{first['id']}", {name: None}))
    equal(api.call("GET", f"/items/{first['id']}"), first)

    grace = Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)
    equal(grace.call("GET", "/items")["items"], [])
    refused(422, lambda: grace.call("POST", "/items", item))  # the category is Ada's
    theirs = f"/items/{api.call('GET', '/items')['items'][0]['id']}"
    for method, body in (("GET", None), ("PATCH", {"title": "Mine"}), ("DELETE", None)):
        refused(404, lambda: grace.call(method, theirs, body))
    grace.call("DELETE", "/session")
    refused(401, lambda: grace.call("GET", "/me"))


def api_from_another_site(app):
    client = Client(app.url)
    sign_in = json.dumps({"email": seed.EMAIL, "password": seed.PASSWORD})
    for origin, preflight, signed_in, allowed in ((OTHER_SITE, 204, 201, OTHER_SITE), ("https://elsewhere.example", 405, 403, None)):
        asked = client.request("OPTIONS", "/api/v1/sessions", headers={"Origin": origin, "Access-Control-Request-Method": "POST"})
        answer = client.request("POST", "/api/v1/sessions", sign_in, {"Origin": origin, "Content-Type": "application/json"})
        equal((asked.status, answer.status), (preflight, signed_in))
        for a in (asked, answer, client.request("GET", "/api/v1/items", headers={"Origin": origin})):
            equal(a.headers["Access-Control-Allow-Origin"], allowed)
    with Events(app.url, ada(app).token, OTHER_SITE) as events:
        equal(events.answer.headers["Access-Control-Allow-Origin"], OTHER_SITE)


def references(app):
    api = ada(app)
    category = api.call("POST", "/categories", {"name": "Short-lived"})["id"]
    person = api.call("POST", "/people", {"name": "Short-lived"})["id"]
    item = api.call("POST", "/items", {**SMALL_ITEM, "category_id": category, "person_id": person})["id"]
    reading = api.call("POST", "/readings", {"value": 1, "taken_at": START, "item_id": item})["id"]
    api.call("DELETE", f"/people/{person}")
    equal(api.call("GET", f"/items/{item}")["person_id"], None)
    api.call("DELETE", f"/categories/{category}")
    refused(404, lambda: api.call("GET", f"/items/{item}"))
    refused(404, lambda: api.call("GET", f"/readings/{reading}"))


def files(app):
    browser = browser_of(app)
    api = ada(app)
    image, other = seed.picture(200, 0, 0), seed.picture(0, 200, 0)
    browser.open("/photos")
    browser.submit("/photos", title="Uploaded", image_id=File("a.png", image), document_id=File("a.txt", b"Text"))
    equal((browser.status, browser.path), (200, "/photos"))
    path = browser.page.links["Uploaded"]
    edit = path + "/edit"
    photo = api.call("GET", path)
    first = photo["image_id"]
    about = api.call("GET", f"/files/{first}")
    equal((about["name"], about["media_type"], about["size"]), ("a.png", "image/png", len(image)))
    equal(api.download(first), image)

    # Saving without choosing a file keeps the ones that are there.
    browser.open(edit)
    browser.submit(path, title="Renamed")
    equal(without_stamp(api.call("GET", path)), {**without_stamp(photo), "title": "Renamed"})
    browser.open(edit)
    browser.submit(path, image_id=File("b.png", other))
    equal(api.download(api.call("GET", path)["image_id"]), other)
    equal(api.call("GET", path)["document_id"], photo["document_id"])
    browser.open(edit)
    browser.submit(path, **{"document_id.remove": 1})
    equal(api.call("GET", path)["document_id"], None)

    # The content decides what a file is, and not its name. An image is required.
    browser.open("/photos")
    browser.submit("/photos", title="Program", image_id=File("fake.png", b"\x7fELF\0\0\0"))
    equal(browser.status, 422)
    browser.open("/photos")
    browser.submit("/photos", title="Nothing chosen")
    equal(browser.status, 422)
    refused(422, lambda: api.call("POST", "/photos", {"title": "No image"}))
    refused(422, lambda: api.upload("fake.png", b"\x7fELF\0\0\0"))

    # Nobody else can open a file, or put it in a record of their own.
    grace = Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)
    refused(404, lambda: grace.download(first))
    refused(422, lambda: grace.call("POST", "/photos", {"title": "Mine", "image_id": first}))
    page = browser_of(app, seed.OTHER_EMAIL)
    page.open(f"/files/{first}")
    equal(page.status, 404)
    api.call("DELETE", path)


def visitors_read(app):
    """Articles have ANYONE_CAN_READ, and only the person who added one can change it."""
    api = ada(app)
    article = api.call("POST", "/articles", {"title": "For everyone", "body": "Read this."})
    path = f"/articles/{article['id']}"
    changes = (("PATCH", path, {"title": "Mine"}), ("DELETE", path, None))

    visitor = Browser(app.url)
    visitor.open("/")
    assert "Articles" in visitor.page.links and "Items" not in visitor.page.links
    visitor.open("/articles")
    equal((visitor.status, visitor.page.forms), (200, {"/articles": {"q": ""}}))
    assert "Add an article" not in visitor.page.text
    visitor.open(visitor.page.links["For everyone"])
    assert "Read this." in visitor.page.text and "Edit" not in visitor.page.links
    for closed in (path + "/edit", "/items"):
        visitor.open(closed)
        equal(visitor.path, "/sign-in")
    visitor.open("/articles", {"title": "Spam", "body": "Spam"})
    equal(visitor.path, "/sign-in")
    nobody = Api(app.url)
    equal(nobody.call("GET", path), article)
    assert article in nobody.call("GET", "/articles")["articles"]
    for method, where, body in (("POST", "/articles", {"title": "Spam", "body": "Spam"}), *changes):
        refused(401, lambda: nobody.call(method, where, body))
    refused(401, lambda: Api(app.url, "ended").call("GET", path))

    grace = Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)
    equal(grace.call("GET", path), article)
    for method, where, body in changes:
        assert "Only the person who added this article" in refused(403, lambda: grace.call(method, where, body))
    page = browser_of(app, seed.OTHER_EMAIL)
    page.open(path)
    assert "Read this." in page.page.text and "Edit" not in page.page.links
    page.open(path + "/edit")
    equal(page.status, 403)
    page.open(path, {"title": "Mine", "body": "Mine", "updated_at": article["updated_at"]})
    equal(page.status, 403)
    equal(api.call("GET", path), article)
    public_files(app, api, visitor, nobody, grace, article)
    api.call("DELETE", path)


def public_files(app, api, visitor, nobody, grace, article):
    """Everyone can open the picture of an article for as long as the article holds it, and no other file."""
    image = seed.picture(0, 0, 200)
    shown, unused, private = (api.upload(name, image) for name in ("shown.png", "unused.png", "private.png"))
    photo = api.call("POST", "/photos", {"title": "Private", "image_id": private})
    path = f"/articles/{article['id']}"
    api.call("PATCH", path, {"picture_id": shown})
    visitor.open(path)
    visitor.open(visitor.page.links["Picture"])
    equal((visitor.status, visitor.path), (200, f"/files/{shown}"))
    equal((nobody.download(shown), grace.download(shown)), (image, image))
    refused(422, lambda: grace.call("POST", "/articles", {"title": "Mine", "body": "Mine", "picture_id": shown}))

    def closed(*ids):
        for file in ids:
            visitor.open(f"/files/{file}")
            equal(visitor.path, "/sign-in")
            for other in (nobody, grace):
                refused(404, lambda: other.download(file))
                refused(404, lambda: other.call("GET", f"/files/{file}"))
            equal(api.download(file), image)

    closed(unused, private)
    api.call("PATCH", path, {"picture_id": None})
    closed(shown)
    api.call("DELETE", f"/photos/{photo['id']}")


def api_docs(app):
    browser = browser_of(app)
    browser.open("/api/v1/docs")
    equal(browser.status, 200)
    browser.open("/api/v1/openapi.json")
    paths = json.loads(browser.html)["paths"]
    for many in ("categories", "people", "items", "readings", "photos", "articles"):
        listed = [set(methods) & {"get", "post", "patch", "delete"} for path, methods in sorted(paths.items()) if path.removeprefix("/api/v1").split("/{")[0] == "/" + many]
        equal(listed, [{"get", "post"}, {"get", "patch", "delete"}])
    assert any(path.endswith("/overview") for path in paths)


def assistant_tools(app):
    browser = browser_of(app)
    token = token_of(app, browser)
    assistant = Assistant(app.url, token)
    equal(assistant.initialize()["serverInfo"]["name"], "kitchen_sink")
    tools = {t["name"]: t for t in assistant.send("tools/list")["result"]["tools"]}
    expected = {"get_overview"}
    for one, many in (("category", "categories"), ("person", "people"), ("item", "items"), ("reading", "readings"), ("photo", "photos"), ("article", "articles")):
        expected |= {f"list_{many}", f"create_{one}", f"update_{one}"}
    equal(set(tools), expected)

    api = ada(app)
    category = first_category(api)
    made = assistant.call("create_item", **SMALL_ITEM, category_id=category, rating=3)
    equal(api.call("GET", f"/items/{made['id']}"), made)
    changed = assistant.call("update_item", id=made["id"], changes={"rating": None, "title": "Renamed"})
    equal(without_stamp(changed), {**without_stamp(made), "rating": None, "title": "Renamed"})
    assert changed in assistant.call("list_items")["items"]
    equal(assistant.call("list_items", search="RENAMED", limit=5), {"items": [changed]})
    equal(len(assistant.call("list_readings", limit=1)["readings"]), 1)
    assert "search" not in tools["list_readings"]["inputSchema"]["properties"]  # it has no text
    for name, arguments, reason in (("list_items", {"limit": 0}, "from 1 to 500"), ("list_items", {"limit": "ten"}, "limit"), ("list_readings", {"limit": 501}, "from 1 to 500")):
        try:
            assistant.call(name, **arguments)
        except ToolError as e:
            assert reason in str(e), str(e)
        else:
            raise AssertionError(f"{name} accepted {arguments}")
    for arguments, reason in (({"rating": 6}, "from 1 to 5"), ({"category_id": 999_999}, "one of your categories"), ({"surprise": 1}, "")):
        try:
            assistant.call("create_item", **{**SMALL_ITEM, "category_id": category, **arguments})
        except ToolError as e:
            assert reason in str(e), str(e)
        else:
            raise AssertionError(f"a tool accepted {arguments}")
    api.call("DELETE", f"/items/{made['id']}")

    refused(401, lambda: Assistant(app.url, "wrong").initialize())
    equal(Api(app.url, token).call("GET", "/me")["email"], seed.EMAIL)  # the same token works for the API

    # Current clients describe each request in headers, and send no handshake.
    meta = {"io.modelcontextprotocol/protocolVersion": "2026-07-28", "io.modelcontextprotocol/clientInfo": {"name": "check", "version": "1"},
            "io.modelcontextprotocol/clientCapabilities": {}}
    message = {"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "list_people", "arguments": {}, "_meta": meta}}
    answer = Client(app.url).request("POST", "/mcp", json.dumps(message), {
        "Authorization": f"Bearer {token}", "Content-Type": "application/json", "Accept": "application/json, text/event-stream",
        "MCP-Protocol-Version": "2026-07-28", "Mcp-Method": "tools/call", "Mcp-Name": "list_people"})
    equal(answer.status, 200)
    assert tool_answer(answer.json())["people"]

    # The same server over stdio, for clients that start a program.
    lines = [
        {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "check", "version": "1"}}},
        {"jsonrpc": "2.0", "method": "notifications/initialized"},
        {"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "list_people", "arguments": {}}},
    ]
    done = app.run("mcp", input="".join(json.dumps(line) + "\n" for line in lines), KITCHEN_SINK_TOKEN=token)
    equal(done.returncode, 0)
    assert tool_answer(json.loads(done.stdout.splitlines()[-1]))["people"]

    browser.open("/connect")
    revoke = [action for action in browser.page.forms if action.endswith("/revoke")][-1]
    browser.submit(revoke)
    refused(401, lambda: assistant.send("tools/list"))


def admin_site(app):
    password = app.create_admin(seed.ADMIN)
    visitor = browser_of(app)
    visitor.open("/admin")
    equal(visitor.path, "/admin/sign-in")
    admin = Browser(app.url)
    admin.open("/admin/sign-in")
    admin.submit("/admin/sign-in", email=seed.ADMIN, password=password)
    equal((admin.status, admin.path), (200, "/admin"))
    for table in ("users", "access_tokens", "categories", "people", "items", "readings", "photos", "articles", "files"):
        admin.open(f"/admin/{table}")
        equal(admin.status, 200)
        admin.open(f"/admin/{table}/new")
        equal(admin.status, 404 if table in ("access_tokens", "files") else 200)

    api = ada(app)
    person = api.call("POST", "/people", {"name": "Before"})["id"]
    path = f"/admin/people/{person}"
    admin.open(path)
    admin.submit(path, name="After", email="after@example.com")
    equal((admin.status, admin.path), (200, "/admin/people"))
    equal(without_stamp(api.call("GET", f"/people/{person}")), {"id": person, "name": "After", "email": "after@example.com"})
    admin.open("/admin/people?q=after%40example.com")
    assert "After" in admin.page.links
    admin.open("/admin")
    assert "After" in admin.page.text, "the change is not in the log"

    # An item has every type of field, so save one unchanged.
    item = api.call("GET", "/items")["items"][-1]
    admin.open(f"/admin/items/{item['id']}")
    admin.submit(f"/admin/items/{item['id']}")
    equal((admin.status, admin.path), (200, "/admin/items"))
    equal(api.call("GET", f"/items/{item['id']}"), item)

    admin.open(path + "/delete")
    admin.submit(path + "/delete")
    refused(404, lambda: api.call("GET", f"/people/{person}"))

    # Turning a user off signs them out everywhere.
    grace = Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)
    user = f"/admin/users/{grace.call('GET', '/me')['id']}"
    admin.open(user)
    admin.submit(user, is_active=0)
    refused(401, lambda: grace.call("GET", "/me"))
    refused(403, lambda: Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD))
    admin.open(user)
    admin.submit(user, is_active=1)
    Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)


def console(app):
    def answer(*words):
        done = app.run("console", "--json", *words)
        equal((done.returncode, done.stderr), (0, ""))
        return json.loads(done.stdout)

    made = answer('categories.create(name: "From the console", owner_id: 1)')
    assert "From the console" in [c["name"] for c in ada(app).call("GET", "/categories")["categories"]]
    equal(answer("--sandbox", f"categories.delete({made['id']})"), {"message": f"Deleted category {made['id']}."})
    equal(answer('categories.where(name ~ "console").count'), 1)
    for secret in ("SELECT * FROM credentials", "SELECT args FROM background_jobs", "users.where(password_hash: null)"):
        done = app.run("console", secret)
        equal((done.returncode, done.stdout), (1, ""))
    # A script stops at the first line that fails, and the sandbox undoes what came before it.
    done = app.run("console", "--sandbox", input=f"categories.delete({made['id']})\nnonsense\ncategories.count\n")
    equal((done.returncode, len(done.stdout.splitlines())), (1, 1))
    equal(answer(f"categories.find({made['id']})")["name"], "From the console")
    answer(f"categories.delete({made['id']})")


def custom_overview(app):
    api = ada(app)
    items = api.call("GET", "/items")["items"]
    overview = api.call("GET", "/overview")
    equal((overview["items"], overview["featured"], overview["quantity"]), (len(items), sum(i["is_featured"] for i in items), sum(i["quantity"] for i in items)))
    equal([u["id"] for u in overview["upcoming"]], [i["id"] for i in sorted(items, key=lambda i: i["starts_at"]) if i["starts_at"] > time.time()][:5])
    browser = browser_of(app)
    browser.open("/overview")
    assert "Weekend in Turin" in browser.page.links
    equal(Assistant(app.url, token_of(app, browser)).call("get_overview"), overview)


def live_updates(app):
    api, browser = ada(app), browser_of(app)
    other = browser_of(app, seed.OTHER_EMAIL)
    time.sleep(1)  # A new stream can still hear about what the check before this one changed in the last half second.
    with Events(app.url, api.token) as events, Events(app.url, token_of(app, other)) as others:
        equal(events.next(), ("ready", {}))
        equal(others.next(), ("ready", {}))
        item = api.call("POST", "/items", {"title": "Live", "description": "x", "quantity": 1, "is_featured": False, "starts_at": 1, "category_id": first_category(api)})
        equal(events.next(), ("changed", {"resource": "items"}))
        browser.open(f"/items/{item['id']}/edit")
        browser.submit(f"/items/{item['id']}/delete")
        equal(events.next(), ("changed", {"resource": "items"}))
        # Grace's first event is about Grace's own record, so there was none about Ada's.
        grace = Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)
        category = grace.call("POST", "/categories", {"name": "Mine"})
        equal(others.next(), ("changed", {"resource": "categories"}))
        grace.call("DELETE", f"/categories/{category['id']}")
        api.call("DELETE", "/session")
        again = ada(app)
        again.call("DELETE", f"/categories/{again.call('POST', '/categories', {'name': 'Short'})['id']}")
        equal(events.next(), ("signed_out", {}))
    refused(401, lambda: Api(app.url).call("GET", "/changes"))
    for path in ("/items", "/overview"):
        browser.open(path)
        assert '<script src="/live.js"' in browser.html, f"{path} doesn't stay up to date"


def background_jobs(app):
    api = ada(app)
    before = len(api.call("GET", "/readings")["readings"])
    featured = api.call("GET", "/overview")["featured"]

    def wait_for(readings):
        for _ in range(100):
            if len(api.call("GET", "/readings")["readings"]) == readings:
                return
            time.sleep(0.1)
        raise AssertionError("the job did not run within 10 seconds")

    browser = browser_of(app)
    browser.open("/overview")
    browser.submit("/overview/readings")
    equal((browser.status, browser.path), (200, "/overview"))
    wait_for(before + featured)

    # The second run finds today's readings, except for the one that is removed here.
    newest = api.call("GET", "/readings")["readings"][0]["id"]
    api.call("DELETE", f"/readings/{newest}")
    api.call("POST", "/overview/readings")
    wait_for(before + featured)

    # A job that can't work is shown to admins, who can run it again.
    database = sqlite3.connect(app.database, timeout=10)
    with database:
        database.execute("INSERT INTO background_jobs(name, args, run_at) VALUES('no_such_job', '{}', 0)")
    for _ in range(100):
        if database.execute("SELECT state FROM background_jobs WHERE name = 'no_such_job'").fetchone() == ("failed",):
            break
        time.sleep(0.1)
    database.close()
    admin = Browser(app.url)
    admin.open("/admin/sign-in")
    admin.submit("/admin/sign-in", email=seed.ADMIN, password=app.create_admin(seed.ADMIN))
    admin.open("/admin/background_jobs")
    assert "no_such_job" in admin.page.links, "the failed job is not in the admin"
    admin.open(admin.page.links["no_such_job"])
    assert "Run again" in admin.page.text


def mail_to(app, address, subject):
    """The text of the newest message to `address`, which a job writes a moment after it was asked for."""
    for _ in range(100):
        for file in sorted((app.folder / "mail").glob("*.txt"), key=lambda f: f.stat().st_mtime_ns, reverse=True):
            text = file.read_text()
            if f"\nTo: {address}\nSubject: {subject}\n" in text and text.endswith("\n"):
                return text
        time.sleep(0.1)
    raise AssertionError(f"no mail to {address} about {subject}")


def email(app):
    browser = browser_of(app)
    browser.open("/overview")
    browser.submit("/overview/email")
    equal((browser.status, browser.path), (200, "/overview"))
    assert "Weekend in Turin" in mail_to(app, seed.EMAIL, "Coming up in your kitchen sink")
    grace = Api(app.url).sign_in(seed.OTHER_EMAIL, seed.PASSWORD)
    refused(422, lambda: grace.call("POST", "/overview/email"))  # nothing of Grace's starts soon


def password_reset(app):
    address, old, new = "forgetful@example.com", "the first password", "the second password"
    signed_in = Browser(app.url)
    signed_in.open("/sign-up")
    signed_in.submit("/sign-up", name="Forgetful", email=address, password=old)
    equal(signed_in.status, 200)

    browser = Browser(app.url)
    answers = []
    for asked in ("nobody@example.com", address):
        browser.open("/sign-in")
        browser.open(next(link for link in browser.page.links.values() if link == "/forgot-password"))
        browser.submit("/forgot-password", email=asked)
        answers.append((browser.status, browser.html))
    equal(answers[0], answers[1])  # it doesn't tell who has an account
    link = re.search(r"http\S+", mail_to(app, address, "Reset your password for Kitchen sink")).group()
    assert link.startswith(f"{app.url}/reset-password?"), link
    assert not any("nobody@" in file.read_text() for file in (app.folder / "mail").iterdir())

    path = link.removeprefix(app.url)
    browser.open(path)
    browser.submit("/reset-password", password="short")
    equal(browser.status, 422)
    browser.submit("/reset-password", password=new)
    equal(browser.status, 200)
    signed_in.open("/items")
    equal(signed_in.path, "/sign-in")  # signed out everywhere
    refused(401, lambda: Api(app.url).sign_in(address, old))
    Api(app.url).sign_in(address, new)
    browser.open(path)
    browser.submit("/reset-password", password=old)
    equal(browser.status, 422)  # the link works once


def sessions(app):
    here = Browser(app.url)
    here.open("/sign-up")
    here.submit("/sign-up", name="Everywhere", email="everywhere@example.com", password=seed.PASSWORD)
    phone, laptop = (browser_of(app, "everywhere@example.com") for _ in range(2))
    ends = lambda: [action for action in here.page.forms if action.endswith("/end")]
    here.open(here.page.links["Sessions"])
    equal(len(ends()), 3)
    assert "Current session" in here.page.text

    phone.open("/sessions")
    own = re.search(r'Current session.*?action="([^"]+)"', phone.html, re.S).group(1)
    here.submit(own)
    equal((here.path, len(ends())), ("/sessions", 2))
    phone.open("/items")
    equal(phone.path, "/sign-in")

    here.submit("/sessions/end-others")
    equal((here.path, len(ends())), ("/sessions", 1))
    laptop.open("/items")
    equal(laptop.path, "/sign-in")
    here.submit(ends()[0])
    equal(here.path, "/sign-in")


def restart(app):
    before = ada(app).call("GET", "/items")
    equal(app.stop(), 0)
    app.start()
    equal(ada(app).call("GET", "/items"), before)


CHECKS = [
    ("Sample data", sample_data),
    ("Every page in the menu opens", pages_open),
    ("A file in public is served", static_files),
    ("Forms with every field type", forms),
    ("List pages can be searched and paged", list_search_and_pages),
    ("Records that have no name", record_without_a_name),
    ("Pages are private, and refuse forms from other sites", pages_are_guarded),
    ("API: creating an account, signing in and out", api_accounts),
    ("API: every field type, null and partial updates", api_records),
    ("API: wrong input, and other people's records", api_refusals),
    ("API: pages of another website", api_from_another_site),
    ("Deleting a record that others point at", references),
    ("File uploads in forms and the API", files),
    ("Visitors read articles, and only their author changes them", visitors_read),
    ("API docs", api_docs),
    ("Assistant tools over HTTP and stdio", assistant_tools),
    ("Admin", admin_site),
    ("The console, its sandbox and what it hides", console),
    ("The hand-written overview: page, API and tool", custom_overview),
    ("Live updates reach only the people they are for", live_updates),
    ("Background jobs, and a failed one in the admin", background_jobs),
    ("Email, written to files", email),
    ("Choosing a new password through an emailed link", password_reset),
    ("Seeing and ending sessions", sessions),
    ("Stopping and starting keeps the data", restart),
]


def run(app):
    """Runs them all, and returns how many failed."""
    failed = 0
    for name, check in CHECKS:
        started = time.monotonic()
        try:
            check(app)
            print(f"ok    {name} ({time.monotonic() - started:.1f} s)", flush=True)
        except Exception:
            failed += 1
            print(f"FAIL  {name}\n{traceback.format_exc()}", flush=True)
    print(f"\n{len(CHECKS) - failed} of {len(CHECKS)} passed")
    return failed
