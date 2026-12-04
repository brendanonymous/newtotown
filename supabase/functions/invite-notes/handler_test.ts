import { createInviteNotesHandler, parseCommand } from "./handler.ts";
const caller = "00000000-0000-0000-0000-000000000041";
const peer = "00000000-0000-0000-0000-000000000042";
const retry = "00000000-0000-0000-0000-000000000061";
const config = {
  projectURL: "https://project.supabase.co",
  publicKey: "public",
  adminKey: "secret",
};
const request = (value: unknown) =>
  new Request("https://app/invite-notes", {
    method: "POST",
    headers: { Authorization: "Bearer member" },
    body: JSON.stringify(value),
  });
function assert(value: unknown): asserts value {
  if (!value) throw new Error("Assertion failed");
}
function backend(
  result: unknown,
  status = 200,
  missingOwner = false,
  extraPath?: string,
) {
  const calls: { url: string; body: Record<string, unknown> }[] = [];
  const handler = createInviteNotesHandler(
    config,
    ((url, init) => {
      calls.push({
        url: String(url),
        body: init?.body ? JSON.parse(String(init.body)) : {},
      });
      const path = String(url);
      const body = calls.at(-1)!.body;
      if (path.endsWith("/pilot_profile_photo_paths")) {
        const people = body.people as string[];
        const paths = people.filter((id) => !(missingOwner && id === caller))
          .flatMap((id) => [`${id}/profile.jpg`, `${id}/profile-2.jpg`]);
        return Promise.resolve(
          Response.json(extraPath ? [...paths, extraPath] : paths),
        );
      }
      if (path.endsWith("/object/sign/private-photos")) {
        return Promise.resolve(
          Response.json((body.paths as string[]).map((path) => ({
            path,
            signedURL: `/object/sign/private-photos/${path}?token=signature`,
          }))),
        );
      }
      return Promise.resolve(
        path.endsWith("/auth/v1/user")
          ? Response.json({ id: caller })
          : Response.json(result, { status }),
      );
    }) as typeof fetch,
  );
  return { handler, calls };
}
const note = {
  author_id: peer,
  first_name: "Alex",
  body: "Golf Saturday?",
  updated_at: "2026-11-25T10:00:00Z",
  expires_at: "2026-11-26T10:00:00Z",
};
Deno.test("invites inject verified caller and explicitly project safe note fields", async () => {
  const { handler, calls } = backend({
    own: null,
    notes: [{ ...note, gender: "f", date_of_birth: "1990-01-01" }],
  });
  const response = await handler(
    request({ action: "save", body: "Drinks tonight?", retry_id: retry }),
  );
  assert(
    response.status === 200 &&
      response.headers.get("Cache-Control") === "no-store",
  );
  assert(
    JSON.stringify(await response.json()) ===
      JSON.stringify({
        own: null,
        own_photo_url:
          `${config.projectURL}/storage/v1/object/sign/private-photos/${caller}/profile.jpg?token=signature`,
        notes: [{
          ...note,
          photo_url:
            `${config.projectURL}/storage/v1/object/sign/private-photos/${peer}/profile.jpg?token=signature`,
        }],
      }),
  );
  assert(calls[1].body.person === caller && calls[1].body.retry_id === retry);
});
Deno.test("invites reject impersonation, arbitrary audiences, invalid bodies and expiry overrides", () => {
  for (
    const value of [
      null,
      [],
      { action: "list", person: peer },
      { action: "save", body: " ", retry_id: retry },
      { action: "save", body: "x".repeat(121), retry_id: retry },
      { action: "save", body: "bad\0", retry_id: retry },
      { action: "save", body: "Hi", retry_id: retry, expires_at: "2099-01-01" },
      { action: "remove", target_id: peer },
    ]
  ) {
    assert(!parseCommand(value));
  }
  assert(
    parseCommand({ action: "save", body: "😀".repeat(120), retry_id: retry }),
  );
});
Deno.test("invites fail closed on malformed projections and sanitized upstream errors", async () => {
  for (
    const raw of [
      { own: note, notes: [] },
      { own: null, notes: [{ ...note, author_id: caller }] },
      { own: null, notes: [note, note] },
      { own: null, notes: [{ ...note, expires_at: "bad" }] },
    ]
  ) {
    assert(
      (await backend(raw).handler(request({ action: "list" }))).status === 503,
    );
  }
  const response = await backend(
    { code: "internal", secret: "private detail" },
    500,
  ).handler(request({ action: "list" }));
  assert(
    response.status === 503 &&
      !(await response.text()).includes("private detail"),
  );
  assert(
    (await backend({}).handler(
      new Request("https://app/invite-notes", { method: "POST", body: "{}" }),
    )).status === 401,
  );
});

Deno.test("plans sign the owner's avatar even without a plan and tolerate no saved owner photo", async () => {
  const present = backend({ own: null, notes: [] });
  const response = await present.handler(request({ action: "list" }));
  const page = await response.json();
  assert(
    response.status === 200 && page.own === null && page.notes.length === 0,
  );
  assert(page.own_photo_url.includes(`${caller}/profile.jpg`));
  assert(
    JSON.stringify(present.calls[2].body.people) === JSON.stringify([caller]),
  );
  const missing = backend({ own: null, notes: [] }, 200, true);
  const noPhoto = await missing.handler(request({ action: "list" }));
  assert(
    noPhoto.status === 200 && (await noPhoto.json()).own_photo_url === null,
  );
  assert(!missing.calls.some((call) => call.url.includes("/object/sign/")));
});
Deno.test("plans sign only authorized main photos and reject injected private paths", async () => {
  for (
    const extra of [
      `${peer}/selfie.jpg`,
      `00000000-0000-0000-0000-000000000099/profile.jpg`,
    ]
  ) {
    const invalid = backend({ own: null, notes: [note] }, 200, false, extra);
    assert((await invalid.handler(request({ action: "list" }))).status === 503);
    assert(!invalid.calls.some((call) => call.url.includes("/object/sign/")));
  }
  const valid = backend({ own: null, notes: [note] });
  assert((await valid.handler(request({ action: "list" }))).status === 200);
  const signing = valid.calls.find((call) =>
    call.url.includes("/object/sign/")
  )!;
  assert(signing.body.expiresIn === 60);
  assert(
    JSON.stringify(signing.body.paths) ===
      JSON.stringify([`${caller}/profile.jpg`, `${peer}/profile.jpg`]),
  );
});
Deno.test("plans batch up to 100 peers within the metadata RPC's 70-person limit", async () => {
  const notes = Array.from(
    { length: 100 },
    (_, index) => ({
      ...note,
      author_id: `00000000-0000-0000-0000-${
        String(index + 500).padStart(12, "0")
      }`,
    }),
  );
  const test = backend({ own: null, notes });
  const response = await test.handler(request({ action: "list" }));
  assert(
    response.status === 200 && (await response.json()).notes.length === 100,
  );
  const sizes = test.calls.filter((call) =>
    call.url.endsWith("/pilot_profile_photo_paths")
  )
    .map((call) => (call.body.people as string[]).length);
  assert(JSON.stringify(sizes) === "[70,31]");
});
