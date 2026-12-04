import http from "node:http";

const port = Number(process.argv[2] ?? 3485);
const upstreamPort = Number(process.argv[3] ?? 3486);
const streams = new Set();
let interrupted = false;

const server = http.createServer((request, response) => {
  const path = new URL(request.url, "http://127.0.0.1").pathname;
  if (
    request.method === "POST" &&
    (path === "/__m8_local_test/disconnect" ||
      path === "/__m8_local_test/reconnect")
  ) {
    interrupted = path.endsWith("/disconnect");
    if (interrupted) {
      for (const stream of streams) stream.destroy();
    }
    response.writeHead(204).end();
    return;
  }
  const events = path === "/api/events";
  if (interrupted && events) {
    response.writeHead(200, { "Content-Type": "text/event-stream" });
    response.end("retry: 1500\n\n");
    return;
  }
  const outgoing = http.request(
    {
      hostname: "127.0.0.1",
      port: upstreamPort,
      path: request.url,
      method: request.method,
      headers: request.headers,
    },
    (incoming) => {
      response.writeHead(incoming.statusCode, incoming.headers);
      incoming.on("error", () => response.destroy());
      incoming.pipe(response);
    },
  );
  if (events) streams.add(response);
  response.on("close", () => {
    streams.delete(response);
    outgoing.destroy();
  });
  request.on("aborted", () => outgoing.destroy());
  outgoing.on("error", () => {
    if (!response.headersSent) response.writeHead(502).end();
    else response.destroy();
  });
  request.pipe(outgoing);
});
server.listen(port, "127.0.0.1");
