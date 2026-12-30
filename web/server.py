"""HTTPS access to the existing loopback VNC display. No public VNC socket."""
import asyncio
from collections import OrderedDict
from ipaddress import IPv4Address
import os
from pathlib import Path
import secrets
import ssl
import time

from aiohttp import web, WSMsgType

BASE = Path(__file__).resolve().parent
CREDS = Path(os.environ["CREDENTIALS_DIRECTORY"])
HOST = IPv4Address((CREDS / "web-ip").read_text().strip())
PORT = int(os.environ.get("BHL_WEB_PORT", "8443"))
if PORT not in (443, 8443):
    raise RuntimeError("Unsupported HTTPS port")
PASSWORD = (CREDS / "web-key").read_bytes().strip()
if len(PASSWORD) < 24:
    raise RuntimeError("Invalid web key")
COOKIE = "__Host-bhl"
LIFETIME = 12 * 3600
sessions = OrderedDict()
headers = {
    "X-Frame-Options": "SAMEORIGIN",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "same-origin",
    "Cache-Control": "no-store",
    "Content-Security-Policy": "default-src 'self'; script-src 'self' 'unsafe-inline'; "
    "style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; "
    f"connect-src 'self' wss://{HOST}:{PORT}; "
    "frame-ancestors 'self'; base-uri 'none'; form-action 'self'",
}


def active(token):
    return sessions.get(token, 0) > time.monotonic()


def same_origin(req):
    return req.headers.get("Origin") == "https://" + req.host


@web.middleware
async def gate(req, handler):
    token = req.cookies.get(COOKIE, "")
    if req.method == "POST" and not same_origin(req):
        raise web.HTTPForbidden()
    if req.path == "/favicon.ico":
        return web.Response(status=204)
    if req.path == "/package.json" and active(token):
        return web.FileResponse(BASE / "novnc/package.json", headers=headers)
    if req.path == "/" and req.method == "GET" and not active(token):
        return web.FileResponse(BASE / "login.html", headers=headers)
    if req.path != "/login" and not active(token):
        raise web.HTTPUnauthorized()
    response = await handler(req)
    if not response.prepared:
        response.headers.update(headers)
    return response


async def login(req):
    if req.content_type != "application/x-www-form-urlencoded":
        raise web.HTTPBadRequest()
    key = (await req.post()).get("key", "")
    if not secrets.compare_digest(key.encode(), PASSWORD):
        await asyncio.sleep(1)
        raise web.HTTPSeeOther("/?error=1")
    token = secrets.token_urlsafe(32)
    sessions[token] = time.monotonic() + LIFETIME
    while len(sessions) > 16:
        sessions.popitem(last=False)
    response = web.HTTPSeeOther("/")
    response.set_cookie(COOKIE, token, secure=True, httponly=True,
                        samesite="Strict", path="/", max_age=LIFETIME)
    raise response


async def logout(req):
    sessions.pop(req.cookies.get(COOKIE), None)
    response = web.HTTPSeeOther("/")
    response.set_cookie(COOKIE, "", secure=True, httponly=True, path="/", max_age=0)
    raise response


async def page(req):
    return web.FileResponse(BASE / "viewer.html")


async def client(req):
    return web.FileResponse(BASE / "novnc/vnc.html")


async def config(req):
    if req.path == "/defaults.json":
        return web.json_response(dict(quality=4, compression=3))
    return web.json_response(dict(path="websockify", encrypt=True, shared=True,
                                  resize="scale", autoconnect=True))


async def tunnel(req):
    if not same_origin(req):
        raise web.HTTPForbidden()
    token = req.cookies[COOKIE]
    ws = web.WebSocketResponse(protocols=("binary",), compress=False, heartbeat=30,
                               max_msg_size=1024 * 1024)
    if not ws.can_prepare(req).ok:
        raise web.HTTPBadRequest()
    try:
        reader, writer = await asyncio.open_connection("127.0.0.1", 5908)
    except OSError:
        raise web.HTTPServiceUnavailable(text="Chưa mở game. Chạy sudo bhl start.")

    async def downstream():
        while data := await reader.read(65536):
            await ws.send_bytes(data)

    async def upstream():
        async for msg in ws:
            if msg.type != WSMsgType.BINARY:
                break
            writer.write(msg.data)
            await writer.drain()

    async def expiry():
        while active(token):
            await asyncio.sleep(2)

    tasks = []
    try:
        await ws.prepare(req)
        tasks = [asyncio.create_task(fn()) for fn in (downstream, upstream, expiry)]
        await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
    finally:
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)
        writer.close()
        await ws.close()
    return ws


if __name__ == "__main__":
    tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    tls.load_cert_chain(CREDS / "fullchain.pem", CREDS / "privkey.pem")
    app = web.Application(middlewares=[gate], client_max_size=2048)
    app.add_routes([web.get("/", page), web.post("/login", login),
                    web.post("/logout", logout), web.get("/vnc.html", client),
                    web.get("/defaults.json", config), web.get("/mandatory.json", config),
                    web.get("/websockify", tunnel)])
    for name in ("app", "core", "vendor"):
        app.router.add_static("/" + name, BASE / "novnc" / name)
    web.run_app(app, host="0.0.0.0", port=PORT, ssl_context=tls,
                access_log=None, shutdown_timeout=3, print=None)
