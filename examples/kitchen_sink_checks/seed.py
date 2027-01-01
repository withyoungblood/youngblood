"""Sample data and accounts for trying the app on your own computer. It is added through the sign-up page and the API,
as a person and a phone app would."""
import struct
import time
import zlib

from client import Api, Browser

EMAIL = "ada@example.com"
OTHER_EMAIL = "grace@example.com"
ADMIN = "admin@example.com"
PASSWORD = "kitchen sink password"
DAY = 86_400


def picture(red, green, blue, size=320):
    """A square PNG that fades to black."""
    rows = b"".join(b"\0" + bytes(c * (size - x // 2) // size for x in range(size) for c in (red, green, blue)) for _ in range(size))
    parts = (b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)), (b"IDAT", zlib.compress(rows)), (b"IEND", b"")
    return b"\x89PNG\r\n\x1a\n" + b"".join(struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d)) for k, d in parts)


def add(url):
    """Creates the accounts and the records, unless they are there from an earlier run."""
    for email, name in ((EMAIL, "Ada Lovelace"), (OTHER_EMAIL, "Grace Hopper")):
        browser = Browser(url)
        browser.open("/sign-up")
        browser.submit("/sign-up", name=name, email=email, password=PASSWORD)
        if browser.status != 200 and "already has an account" not in browser.page.text:
            raise AssertionError(f"could not create {email}: {browser.page.text}")
    api = Api(url).sign_in(EMAIL, PASSWORD)
    if api.call("GET", "/categories")["categories"]:
        return
    ids = {name: api.call("POST", "/categories", {"name": name})["id"] for name in ("Tools", "Books", "Trips", "Empty")}
    mary = api.call("POST", "/people", {"name": "Mary Somerville", "email": "mary@example.com"})["id"]
    api.call("POST", "/people", {"name": "Charles Babbage"})
    today = int(time.time()) // DAY * DAY
    items = [
        # Every field has a value.
        {"title": "Weekend in Turin", "subtitle": "By train", "description": "Two nights.\n\nBring the good camera.",
         "notes": "Book the seats early.", "quantity": 2, "rating": 5, "is_featured": True, "starts_at": today + 9 * DAY + 32_400,
         "ends_at": today + 11 * DAY + 64_800, "category_id": ids["Trips"], "person_id": mary},
        # Only what is required.
        {"title": "Claw hammer", "description": "The heavy one.", "quantity": 1, "starts_at": today - 30 * DAY, "category_id": ids["Tools"]},
        # Text that is hard to show: markup, quotes, several scripts and a negative number.
        {"title": "<b>Bold</b> & \"quoted\" 'title'", "subtitle": "åäö 漢字 🔨", "description": "<script>alert(1)</script>",
         "quantity": -3, "starts_at": today + 3 * DAY, "category_id": ids["Books"]},
        {"title": "A long title " + "that goes on " * 14, "description": "word " * 2_000, "quantity": 1_000_000_000,
         "starts_at": today + 400 * DAY, "category_id": ids["Books"]},
    ]
    items += [{"title": f"Screwdriver {n:02}", "description": f"Number {n}.", "quantity": n, "rating": n % 5 + 1,
               "starts_at": today - n * DAY, "category_id": ids["Tools"]} for n in range(1, 48)]
    first = [api.call("POST", "/items", item)["id"] for item in items][0]
    image, notes = api.upload("turin.png", picture(212, 42, 37)), api.upload("packing list.txt", b"Camera\nCharger\n")
    api.call("POST", "/photos", {"title": "Turin at dusk", "image_id": image, "document_id": notes, "item_id": first})
    api.call("POST", "/photos", {"title": "No document", "image_id": api.upload("blue.png", picture(30, 90, 200))})
    api.call("POST", "/articles", {"title": "What this app is for", "body": "It shows everything that Youngblood can do.\n\nAnyone can read this page, even without an account."})
    for n in range(3):
        api.call("POST", "/readings", {"value": 20 + n, "taken_at": today - (n + 1) * DAY, "item_id": first})
