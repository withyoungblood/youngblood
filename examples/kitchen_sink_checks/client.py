"""What the checks use to talk to the app: a browser without scripts, a JSON client and an MCP client."""
import html.parser
import http.client
import json
import urllib.parse
import uuid


class File:
    """A file to choose in a form."""

    def __init__(self, name, content):
        self.name, self.content = name, content


def multipart(form):
    """The type and body of a form that has files."""
    mark = uuid.uuid4().hex
    body = b""
    for name, value in form.items():
        body += f'--{mark}\r\nContent-Disposition: form-data; name="{name}"'.encode()
        if isinstance(value, File):
            body += f'; filename="{value.name}"\r\nContent-Type: application/octet-stream\r\n\r\n'.encode() + value.content
        else:
            body += b"\r\n\r\n" + str(value).encode()
        body += b"\r\n"
    return f"multipart/form-data; boundary={mark}", body + f"--{mark}--\r\n".encode()


class Answer:
    def __init__(self, status, headers, body):
        self.status, self.headers, self.body = status, headers, body
        self.text = body.decode(errors="replace")

    def json(self):
        return json.loads(self.text)


class Client:
    def __init__(self, url):
        self.url = url
        self.address = urllib.parse.urlsplit(url).netloc

    def request(self, method, path, body=None, headers=None):
        connection = http.client.HTTPConnection(self.address, timeout=30)
        try:
            connection.request(method, path, body, headers or {})
            answer = connection.getresponse()
            return Answer(answer.status, answer.headers, answer.read())
        finally:
            connection.close()


class Page(html.parser.HTMLParser):
    """The text, links and forms of a page. A form is what a browser would send if it were submitted unchanged."""

    def __init__(self, text):
        super().__init__()
        self.text, self.links, self.forms = "", {}, {}
        self.boxes = set()  # the names of checkboxes, which are sent only when they are ticked
        self.with_files = set()  # the actions of forms that take files
        self.form = self.select = self.textarea = self.link = None
        self.feed(text)

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "form":
            self.form = self.forms.setdefault(a.get("action"), {})
            if a.get("enctype") == "multipart/form-data":
                self.with_files.add(a.get("action"))
        elif tag == "input" and self.form is not None and a.get("type") == "checkbox" and "checked" not in a:
            self.boxes.add(a.get("name"))
        elif tag == "input" and self.form is not None and a.get("type") == "file":
            self.form[a["name"]] = File("", b"")
        elif tag == "input" and self.form is not None and "name" in a:
            self.form[a["name"]] = a.get("value") or ""
        elif tag == "textarea" and self.form is not None:
            self.textarea = a["name"]
            self.form[self.textarea] = ""
        elif tag == "select" and self.form is not None:
            self.select = a["name"]
        elif tag == "option" and self.select and ("selected" in a or self.select not in self.form):
            self.form[self.select] = a.get("value") or ""
        elif tag == "a":
            self.link = a.get("href")

    def handle_endtag(self, tag):
        if tag == "form":
            self.form = None
        elif tag == "select":
            self.select = None
        elif tag == "textarea" and self.textarea:
            # HTML ignores one line break right after the tag.
            self.form[self.textarea] = self.form[self.textarea].removeprefix("\n")
            self.textarea = None
        elif tag == "a":
            self.link = None

    def handle_data(self, data):
        if self.textarea:
            self.form[self.textarea] += data
        else:
            self.text += data
            if self.link:
                self.links[data.strip()] = self.link


class Browser(Client):
    """Keeps cookies, follows redirects and submits forms as a page shows them."""

    def __init__(self, url):
        super().__init__(url)
        self.cookies, self.status, self.path, self.page, self.html = {}, 0, "", None, ""

    def open(self, path, form=None, origin=None, has_files=False):
        for _ in range(5):
            headers = {"Cookie": "; ".join(f"{k}={v}" for k, v in self.cookies.items())} if self.cookies else {}
            if form is None:
                answer = self.request("GET", path, headers=headers)
            else:
                kind, body = multipart(form) if has_files else ("application/x-www-form-urlencoded", urllib.parse.urlencode(form))
                headers.update({"Content-Type": kind, "Origin": origin or self.url})
                answer = self.request("POST", path, body, headers)
            for line in answer.headers.get_all("Set-Cookie") or []:
                name, value = line.split(";")[0].split("=", 1)
                self.cookies[name] = value
            if answer.status != 303:
                break
            path, form = answer.headers["Location"], None
        self.status, self.path, self.html, self.page = answer.status, path, answer.text, Page(answer.text)
        return self.page

    def submit(self, action, **values):
        """Fills in the form that goes to `action` on the current page, and submits it."""
        form = self.page.forms[action]
        unknown = set(values) - set(form) - self.page.boxes
        if unknown:
            raise AssertionError(f"the form {action} has no {', '.join(sorted(unknown))}")
        typed = {k: v if isinstance(v, File) else str(v) for k, v in values.items()}
        return self.open(action, {**form, **typed}, has_files=action in self.page.with_files)


class Refused(Exception):
    def __init__(self, status, detail):
        super().__init__(f"{status} {detail}")
        self.status, self.detail = status, detail


class Api(Client):
    def __init__(self, url, token=None):
        super().__init__(url)
        self.token = token

    def call(self, method, path, body=None):
        """The JSON that an endpoint answers with, or `Refused`."""
        headers = {"Authorization": f"Bearer {self.token}"} if self.token else {}
        if body is not None:
            headers["Content-Type"] = "application/json"
        answer = self.request(method, "/api/v1" + path, None if body is None else json.dumps(body), headers)
        if answer.status >= 400:
            raise Refused(answer.status, answer.json()["detail"])
        return answer.json() if answer.text else None

    def upload(self, name, content):
        """Sends a file, and returns its id."""
        answer = self.request("POST", "/api/v1/files?" + urllib.parse.urlencode({"name": name}), content, {"Authorization": f"Bearer {self.token}"})
        if answer.status != 201:
            raise Refused(answer.status, answer.text)
        return answer.json()["id"]

    def download(self, file):
        answer = self.request("GET", f"/api/v1/files/{file}/content", headers={"Authorization": f"Bearer {self.token}"} if self.token else {})
        if answer.status != 200:
            raise Refused(answer.status, answer.text)
        return answer.body

    def sign_in(self, email, password):
        self.token = self.call("POST", "/sessions", {"email": email, "password": password})["token"]
        return self


class Events(Client):
    """An open stream of live updates."""

    def __init__(self, url, token, origin=None):
        super().__init__(url)
        self.connection = http.client.HTTPConnection(self.address, timeout=5)
        self.connection.request("GET", "/api/v1/changes", headers={"Authorization": f"Bearer {token}", **({"Origin": origin} if origin else {})})
        self.answer = self.connection.getresponse()

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.connection.close()

    def next(self):
        """The name and the JSON of the next event. Fails if none arrives within five seconds."""
        name = None
        while True:
            line = self.answer.readline().decode()
            if not line:
                raise AssertionError(f"the stream ended with status {self.answer.status}")
            if line.startswith("event: "):
                name = line[7:].strip()
            elif line.startswith("data: "):
                return name, json.loads(line[6:])


class ToolError(Exception):
    pass


def tool_answer(message):
    """What a tool answered in a JSON-RPC message, or `ToolError`."""
    if "error" in message:
        raise ToolError(message["error"]["message"])
    result = message["result"]
    text = result["content"][0]["text"]
    if result.get("isError"):
        raise ToolError(text)
    return json.loads(text)


class Assistant(Client):
    """An MCP client over HTTP that uses the protocol from 2025-06-18, as most do."""

    def __init__(self, url, token):
        super().__init__(url)
        self.token, self.version, self.last_id = token, None, 0

    def send(self, method, params=None):
        self.last_id += 1
        headers = {"Authorization": f"Bearer {self.token}", "Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
        if self.version:
            headers["MCP-Protocol-Version"] = self.version
        message = {"jsonrpc": "2.0", "id": self.last_id, "method": method, "params": params or {}}
        answer = self.request("POST", "/mcp", json.dumps(message), headers)
        if answer.status != 200:
            raise Refused(answer.status, answer.text)
        return answer.json()

    def initialize(self):
        result = self.send("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "check", "version": "1"}})["result"]
        self.version = result["protocolVersion"]
        return result

    def call(self, name, **arguments):
        return tool_answer(self.send("tools/call", {"name": name, "arguments": arguments}))
