# Add an MCP Server to MacRemote with a Link

An app or a website that offers an MCP server can have an **Add to MacRemote**
button. The button is a link:

```text
macremote://add-mcp-server?name=<name>&config=<config>
```

- `name`: what the server is called, percent-encoded.
- `config`: a JSON object, UTF-8, encoded as Base64 and then percent-encoded.
  URL-safe Base64 and Base64 without padding work too.

The JSON describes one server, in the shape Claude Desktop and Cursor use.

A command that runs on the person's Mac:

```json
{ "command": "/Applications/Example.app/Contents/MacOS/example-mcp", "args": ["serve"], "env": { "EXAMPLE_MODE": "read" } }
```

`args` and `env` are optional. `command` is a full path or the name of a command
installed on the Mac. There is no shell, so `~`, `$NAME`, and `*` stay as
written.

An address:

```json
{ "url": "https://mcp.example.com/mcp" }
```

It must be `https://`, or `http://` for a server on the same Mac.

## Make a link

```js
const config = { command: "npx", args: ["-y", "example-mcp"] };
const bytes = new TextEncoder().encode(JSON.stringify(config));
const base64 = btoa(String.fromCharCode(...bytes));
const link = "macremote://add-mcp-server"
  + `?name=${encodeURIComponent("Example")}`
  + `&config=${encodeURIComponent(base64)}`;
```

## What happens on the Mac

MacRemote opens **Add MCP Server…** with the fields filled in and says that a
link filled them in. Nothing is saved, started, or contacted until the person
chooses **Add Server**. The server's tools then start **Not Shared**: the person
picks which apps get them.

## What MacRemote refuses

- A link longer than 8,192 bytes.
- Any setting besides `type`, `command`, `args`, `env`, and `url`. Headers and
  keys are refused on purpose: a link ends up in browser history. For a server
  that needs a key, link its address; the person enters the key in the sheet.
- Invisible characters or line breaks in the name, the command, or a value.

A server the person already has under the same name is not replaced.
