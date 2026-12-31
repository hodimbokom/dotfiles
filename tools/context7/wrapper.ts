import { createHash, randomUUID } from "node:crypto";
import { execFileSync } from "node:child_process";
import {
  existsSync,
  lstatSync,
  mkdirSync,
  readFileSync,
  renameSync,
  rmdirSync,
  writeFileSync,
} from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";
import { setTimeout as sleep } from "node:timers/promises";

const cfg = JSON.parse(
  readFileSync(new URL("./config.json", import.meta.url), "utf8"),
);
const day = 86400000;
const hash = (s: string) => createHash("sha256").update(s).digest("hex");
const digest = /^[0-9a-f]{64}$/;
const validTime = (n: number) =>
  Number.isSafeInteger(n) && n >= 0 && n < 8640000000000000;
const fail = (reason: string): never => {
  throw new Error(reason);
};
type Attempt = {
  at: number;
  task: string;
  key: string;
  outcome: string;
  until: number;
};
type Runtime = {
  dir: string;
  now: () => number;
  key: () => string;
  send: typeof fetch;
};
const live: Runtime = {
  dir: join(homedir(), ".local/state/dotfiles/context7"),
  now: Date.now,
  key: () =>
    execFileSync(
      "/usr/bin/security",
      ["find-generic-password", "-s", "dotfiles-context7-free", "-w"],
      { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], timeout: 10000 },
    ).trim(),
  send: fetch,
};
function atomic(path: string, data: unknown) {
  const tmp = path + "." + randomUUID();
  writeFileSync(tmp, JSON.stringify(data), {
    flag: "wx",
    mode: 0o600,
    flush: true,
  });
  renameSync(tmp, path);
}
function read(path: string) {
  const stat = lstatSync(path);
  if (!stat.isFile() || stat.uid !== process.getuid!() || stat.mode & 0o077)
    fail("unsafe state");
  return JSON.parse(readFileSync(path, "utf8"));
}
function ledger(path: string): Attempt[] {
  const { rows, checksum } = read(path);
  if (!Array.isArray(rows) || checksum !== hash(JSON.stringify(rows)))
    fail("invalid ledger");
  for (const r of rows) {
    if (
      !validTime(r.at) ||
      !validTime(r.until) ||
      !digest.test(r.task) ||
      !digest.test(r.key) ||
      !/^(reserved|network|http|limited|ok|miss)$/.test(r.outcome) ||
      (r.outcome === "limited" && r.until <= r.at)
    )
      fail("invalid attempt");
  }
  return rows;
}
function excerpt(data: any, id: string, version: string) {
  const tag = version.replace(/^v/, "");
  if (
    ![id, id + "/" + tag, id + "/v" + tag].includes(data.libraryId) ||
    (data.version &&
      (data.version.status !== "verified" ||
        data.version.served?.replace(/^v/, "") !== tag ||
        data.version.noMatchIn))
  )
    fail("version mismatch");
  const code = (data.codeSnippets ?? []).map((c: any) => [
    c.codeId,
    c.codeList?.[0]?.code,
  ]);
  const info = (data.infoSnippets ?? []).map((c: any) => [c.pageId, c.content]);
  const hit = [...code, ...info].find(
    ([url, s]) =>
      typeof url === "string" &&
      /^https:\/\/[^\s]{1,350}$/.test(url) &&
      typeof s === "string" &&
      s.trim(),
  );
  if (!hit) fail("no evidence");
  return { version: tag, source: hit[0], excerpt: hit[1].slice(0, 1000) };
}
function retryable(err: any) {
  return (
    err?.name === "TimeoutError" ||
    [
      "ECONNRESET",
      "ETIMEDOUT",
      "EAI_AGAIN",
      "UND_ERR_SOCKET",
      "UND_ERR_CONNECT_TIMEOUT",
    ].includes(err?.cause?.code)
  );
}
function cooldown(response: Response, now: number) {
  const value = response.headers.get("retry-after")?.trim() ?? "";
  const until = /^\d+$/.test(value)
    ? now + Number(value) * 1000
    : Date.parse(value);
  return validTime(until) && until > now ? until : now + day;
}

// Injection is only for offline tests. The CLI has no endpoint, key or state overrides.
export async function lookup(args: string[], rt: Runtime = live) {
  const [role, taskId, pkg, repo, tag, q, approval] = args;
  const query = q?.trim().replace(/\s+/g, " ");
  if (
    !["root", "implementer"].includes(role) ||
    !taskId ||
    !pkg ||
    !repo ||
    !tag ||
    !query ||
    !/^[\w.-]{1,96}$/.test(taskId) ||
    !/^(@[\w.-]+\/)?[\w.-]{1,80}$/.test(pkg) ||
    !/^\/[\w-]+\/[\w-][\w.-]{0,90}$/.test(repo) ||
    !/^v?\d+(\.\d+){1,3}(-[\w.-]+)?$/.test(tag) ||
    !/^[a-z0-9 .,?()_+\-]{4,180}$/i.test(query) ||
    /(?:password|secret|bearer|authorization|api.?key|token|sk-|[a-z0-9_-]{36})/i.test(
      query + " " + repo + " " + pkg,
    ) ||
    args.length > 7 ||
    (approval !== undefined &&
      (role !== "root" || approval !== "--approve-gap"))
  )
    fail("invalid or forbidden request");
  for (const [k, limit] of Object.entries({
    soft: 2,
    hard: 4,
    day: 30,
    month: 900,
    docsDays: 7,
    idDays: 30,
    networkRetries: 1,
  })) {
    if (!Number.isInteger(cfg[k]) || cfg[k] < 1 || cfg[k] > limit)
      fail("invalid limits");
  }
  const task = hash(taskId),
    id = repo.toLowerCase(),
    name = pkg.toLowerCase();
  const path = join(rt.dir, "attempts.json"),
    lock = join(rt.dir, "lock");
  mkdirSync(rt.dir, { recursive: true, mode: 0o700 });
  const stat = lstatSync(rt.dir);
  if (
    !stat.isDirectory() ||
    stat.uid !== process.getuid!() ||
    stat.mode & 0o077
  )
    fail("unsafe directory");
  for (let i = 0; ; i++) {
    try {
      mkdirSync(lock, { mode: 0o700 });
      break;
    } catch (e: any) {
      if (e.code !== "EEXIST" || i >= 350) fail("busy");
      await sleep(100);
    }
  }
  try {
    const initialized = join(rt.dir, "initialized");
    if (!existsSync(initialized)) {
      if (existsSync(path)) fail("missing marker");
      atomic(path, { rows: [], checksum: hash("[]") });
      atomic(initialized, true);
    }
    const rows = ledger(path);
    const persist = () =>
      atomic(path, { rows, checksum: hash(JSON.stringify(rows)) });
    const mine = rows.filter((r) => r.task === task);
    let credential: string | undefined;
    async function request(
      key: string,
      url: () => Promise<URL>,
      ttl: number,
      parse: (data: any) => any,
    ) {
      const file = join(rt.dir, key + ".json");
      if (existsSync(file)) {
        const cached = read(file);
        if (!validTime(cached.at) || cached.at > rt.now() || cached.key !== key)
          fail("invalid cache");
        if (rt.now() - cached.at < ttl * day) return parse(cached.data);
      }
      if (mine.some((r) => r.key === key)) fail("already attempted");
      const target = await url();
      for (let n = 0; ; n++) {
        const at = rt.now(),
          date = new Date(at).toISOString();
        if (
          rows.some((r) => r.at > at || r.until > at) ||
          mine.some((r) => r.outcome === "limited")
        )
          fail("cooldown");
        if (mine.length >= cfg.hard || (mine.length >= cfg.soft && !approval))
          fail("task cap");
        const month = rows.filter((r) =>
          new Date(r.at).toISOString().startsWith(date.slice(0, 7)),
        );
        if (
          month.length >= cfg.month ||
          month.filter((r) =>
            new Date(r.at).toISOString().startsWith(date.slice(0, 10)),
          ).length >= cfg.day
        )
          fail("shared cap");
        credential ??= rt.key();
        if (!credential) fail("no key");
        const row = { at, task, key, outcome: "reserved", until: 0 };
        rows.push(row);
        mine.push(row);
        persist();
        let response: Response;
        try {
          response = await rt.send(target, {
            headers: { Authorization: "Bearer " + credential },
            redirect: "error",
            signal: AbortSignal.timeout(8000),
          });
        } catch (e) {
          row.outcome = "network";
          persist();
          if (n < cfg.networkRetries && retryable(e)) continue;
          fail("transport failed");
        }
        if (!response!.ok) {
          row.outcome = "http";
          if (response!.status === 429) {
            row.outcome = "limited";
            row.until = cooldown(response!, rt.now());
          }
          persist();
          await response!.body?.cancel();
          fail("HTTP failure");
        }
        row.outcome = "miss";
        persist();
        const data = await response!.json();
        const result = parse(data);
        atomic(file, { key, at, data });
        row.outcome = "ok";
        persist();
        return result;
      }
    }
    const version = tag.replace(/^v/, "");
    const docsKey = hash(
      JSON.stringify(["context", id, version, query.toLowerCase()]),
    );
    const resolveKey = hash(JSON.stringify(["resolve", name, id, version]));
    let exact = version;
    const result = await request(
      docsKey,
      async () => {
        const search = new URL("https://context7.com/api/v2/libs/search");
        search.search = new URLSearchParams({
          libraryName: name,
          query,
        }).toString();
        exact = await request(
          resolveKey,
          async () => search,
          cfg.idDays,
          (data) => {
            const matches = data.results.filter(
              (r: any) => r.id?.toLowerCase() === id,
            );
            if (matches.length !== 1) fail("ambiguous library");
            const tags = matches[0].versions.filter(
              (s: string) => s === version || s === "v" + version,
            );
            if (tags.length !== 1) fail("unsupported version");
            return tags[0];
          },
        );
        const url = new URL("https://context7.com/api/v2/context");
        url.search = new URLSearchParams({
          libraryId: id + "/" + exact,
          query,
          type: "json",
        }).toString();
        return url;
      },
      cfg.docsDays,
      (data) => excerpt(data, id, exact),
    );
    return { ...result, cache: docsKey };
  } finally {
    rmdirSync(lock);
  }
}

if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  lookup(process.argv.slice(2))
    .then((result) => console.log(JSON.stringify(result)))
    .catch(() => {
      console.error(
        "Context7 unavailable or blocked. Use version-matched official docs.",
      );
      process.exitCode = 1;
    });
}
