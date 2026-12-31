import test from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, rmSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fork } from "node:child_process";
import { lookup } from "../../tools/context7/wrapper.ts";

const day = 86400000;
const args = (id = "ticket", q = "fetch return type", v = "1.0") => [
  "root",
  id,
  "pkg",
  "/org/pkg",
  v,
  q,
];
const reply = (url) =>
  Response.json(
    url.pathname.endsWith("search")
      ? { results: [{ id: "/org/pkg", versions: ["v1.0", "2.0"] }] }
      : {
          libraryId: url.searchParams.get("libraryId"),
          infoSnippets: [
            { content: "public docs", pageId: "https://example.org/ref" },
          ],
        },
  );
const start = Date.UTC(2026, 0, 1);
if (process.send) {
  await lookup(args(), {
    dir: process.argv[2],
    now: () => start,
    key: () => "fake",
    send: async (url) => {
      process.send("call");
      await new Promise((r) => setTimeout(r, 60));
      return reply(url);
    },
  });
} else {
  function setup(t) {
    const dir = mkdtempSync(join(tmpdir(), "c7 test "));
    t.after(() => rmSync(dir, { recursive: true, force: true }));
    let now = start;
    const calls = [];
    const rt = {
      dir,
      now: () => now,
      key: () => "fake-value",
      send: async (url, opts) => {
        assert.equal(opts.headers.Authorization, "Bearer fake-value");
        calls.push(url);
        return reply(url);
      },
    };
    return {
      rt,
      calls,
      advance: (n) => (now += n * day),
      path: join(dir, "attempts.json"),
    };
  }
  test("reject before transport, absent key, corrupt state", async (t) => {
    const { rt, calls, path } = setup(t);
    for (const role of ["local", "knowledge", "dotfiles", "review", "testing"])
      await assert.rejects(lookup([role, ...args().slice(1)], rt));
    for (const a of [
      args(""),
      args("t", "Bearer abc"),
      args("t", "https://private"),
      args("t", "read /etc"),
    ])
      await assert.rejects(lookup(a, rt));
    await assert.rejects(lookup(args(), { ...rt, key: () => "" }));
    writeFileSync(path, "{}");
    await assert.rejects(lookup(args(), rt));
    assert.equal(calls.length, 0);
  });
  test("cold, normalized warm, version isolation and independent expirations", async (t) => {
    const { rt, calls, path, advance } = setup(t);
    const first = await lookup(args(), rt);
    assert.equal(first.version, "1.0");
    assert.equal(calls.length, 2);
    assert.equal(calls[1].searchParams.get("libraryId"), "/org/pkg/v1.0");
    assert.deepEqual(
      await lookup(args("t2", "FETCH  return type", "v1.0"), rt),
      first,
    );
    assert.equal(calls.length, 2);
    assert.equal(
      (await lookup(args("t2", "fetch return type", "2.0"), rt)).version,
      "2.0",
    );
    assert.equal(calls.length, 4);
    advance(7);
    await lookup(args("t3"), rt);
    assert.equal(calls.length, 5);
    advance(23);
    await lookup(args("t4"), rt);
    assert.equal(calls.length, 7);
    assert.doesNotMatch(
      readFileSync(path, "utf8"),
      /fake-value|ticket|org|return type|public docs/,
    );
  });
  test("separate processes coalesce", async (t) => {
    const { rt } = setup(t);
    let count = 0;
    await Promise.all(
      [1, 2, 3].map(
        () =>
          new Promise((resolve, reject) => {
            const child = fork(new URL(import.meta.url), [rt.dir], { env: {} });
            child.on("message", () => count++);
            child.on("exit", (c) => (c ? reject(Error(String(c))) : resolve()));
          }),
      ),
    );
    assert.equal(count, 2);
  });
  test("restart, named root approval and hard cap", async (t) => {
    const { rt, calls } = setup(t);
    await lookup(args(), rt);
    const more = args("ticket", "another symbol");
    await assert.rejects(lookup(more, { ...rt }), /cap/);
    await assert.rejects(
      lookup(["implementer", ...more.slice(1), "--approve-gap"], rt),
    );
    await lookup([...more, "--approve-gap"], rt);
    await lookup([...args("ticket", "third symbol"), "--approve-gap"], rt);
    await assert.rejects(
      lookup([...args("ticket", "fourth symbol"), "--approve-gap"], rt),
      /cap/,
    );
    assert.equal(calls.length, 4);
  });
  test("network retry reserved, HTTP errors and misses never retried", async (t) => {
    const { rt, calls, path } = setup(t);
    const normal = rt.send;
    let n = 0;
    rt.send = async (...a) => {
      if (!n++) throw new Error("offline", { cause: { code: "ECONNRESET" } });
      return normal(...a);
    };
    await assert.rejects(lookup(args(), rt), /cap/);
    assert.equal(JSON.parse(readFileSync(path)).rows.length, 2);
    await lookup([...args(), "--approve-gap"], rt);
    assert.equal(calls.length, 2);
    for (const response of [
      new Response("", { status: 503 }),
      Response.json({}),
      Response.json({
        libraryId: "/org/pkg",
        version: { status: "unverified" },
      }),
    ]) {
      const a = args("job" + n, "question " + n);
      rt.send = async () => {
        n++;
        return response;
      };
      const before = n;
      await assert.rejects(lookup(a, rt));
      await assert.rejects(lookup(a, rt));
      assert.equal(n, before + 1);
    }
  });
  test("429 shared cooldown and permanent task stop", async (t) => {
    const { rt, advance } = setup(t);
    let count = 0;
    rt.send = async (url) =>
      ++count === 1
        ? new Response("", { status: 429, headers: { "Retry-After": "120" } })
        : reply(url);
    await assert.rejects(lookup(args(), rt));
    await assert.rejects(lookup(args("new"), rt));
    assert.equal(count, 1);
    advance(1);
    await assert.rejects(lookup(args("ticket", "something else", "2.0"), rt));
    await lookup(args("new"), rt);
    assert.equal(count, 3);
  });
  test("UTC daily and calendar monthly caps survive reopening", async (t) => {
    const { rt, calls, path, advance } = setup(t);
    // Seed valid reservations from the same transport to avoid 900 fsyncs.
    await lookup(args(), rt);
    const { createHash } = await import("node:crypto");
    const { rows } = JSON.parse(readFileSync(path));
    const row = rows[0];
    for (let i = 2; i < 900; i++)
      rows.push({
        ...row,
        at: start + Math.floor(i / 30) * day,
        task: createHash("sha256").update(String(i)).digest("hex"),
      });
    writeFileSync(
      path,
      JSON.stringify({
        rows,
        checksum: createHash("sha256")
          .update(JSON.stringify(rows))
          .digest("hex"),
      }),
    );
    advance(29);
    await assert.rejects(lookup(args("a", "new item"), rt), /shared cap/);
    advance(1);
    await assert.rejects(lookup(args("a", "new item"), rt), /shared cap/);
    advance(1);
    await lookup(args("a", "new item"), rt);
    assert.equal(calls.length, 4);
  });
}
