import {
  type AuthConfiguration,
  authenticate,
  isUUID,
} from "../_shared/auth.ts";
import { signProfilePhotos } from "../_shared/profile-photos.ts";
import { jsonReply, readJSON } from "../_shared/http.ts";

type Command = { action: "list" | "remove" } | {
  action: "save";
  body: string;
  retry_id: string;
};
export function parseCommand(value: unknown): Command | undefined {
  if (!value || typeof value !== "object" || Array.isArray(value)) return;
  const v = value as Record<string, unknown>;
  const keys = Object.keys(v).sort().join(",");
  if (["list", "remove"].includes(String(v.action)) && keys === "action") {
    return { action: v.action as "list" | "remove" };
  }
  if (
    v.action === "save" && keys === "action,body,retry_id" &&
    typeof v.body === "string" && v.body.trim().length > 0 &&
    Array.from(v.body).length <= 120 && !v.body.includes("\0") &&
    isUUID(v.retry_id)
  ) {
    return { action: "save", body: v.body, retry_id: v.retry_id.toLowerCase() };
  }
}

type Note = {
  author_id: string;
  first_name: string;
  body: string;
  updated_at: string;
  expires_at: string;
};
function note(raw: unknown): Note {
  if (!raw || typeof raw !== "object") throw new Error("Invalid note");
  const n = raw as Record<string, unknown>;
  if (
    !isUUID(n.author_id) || typeof n.first_name !== "string" ||
    typeof n.body !== "string" || !n.body.trim() ||
    Array.from(n.body).length > 120 ||
    typeof n.updated_at !== "string" ||
    !Number.isFinite(Date.parse(n.updated_at)) ||
    typeof n.expires_at !== "string" ||
    !Number.isFinite(Date.parse(n.expires_at))
  ) {
    throw new Error("Invalid note");
  }
  // Explicit public projection: no private profile fields or owner preference.
  return {
    author_id: n.author_id.toLowerCase(),
    first_name: n.first_name,
    body: n.body,
    updated_at: n.updated_at,
    expires_at: n.expires_at,
  };
}

export function createInviteNotesHandler(
  config: AuthConfiguration & { adminKey: string },
  send: typeof fetch = fetch,
) {
  return async (request: Request): Promise<Response> => {
    if (request.method !== "POST") {
      return jsonReply(405, { error: "Method not allowed" });
    }
    try {
      const identity = await authenticate(request, config, send);
      if (identity instanceof Response) return identity;
      let command;
      try {
        command = parseCommand(await readJSON(request, 2048));
      } catch { /* invalid input */ }
      if (!command) {
        return jsonReply(400, { error: "Invalid plan request" });
      }
      const response = await send(
        `${config.projectURL}/rest/v1/rpc/pilot_invite_notes`,
        {
          method: "POST",
          headers: {
            apikey: config.adminKey,
            Authorization: `Bearer ${config.adminKey}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            person: identity.userID,
            operation: command.action,
            content: command.action === "save" ? command.body : null,
            retry_id: command.action === "save" ? command.retry_id : null,
          }),
          signal: AbortSignal.timeout(15_000),
        },
      );
      if (!response.ok) {
        const failure = await response.json();
        if (failure?.code === "22023") {
          return jsonReply(400, { error: "Invalid plan" });
        }
        if (failure?.code === "P0001") {
          return jsonReply(404, { error: "Plans unavailable" });
        }
        if (failure?.code === "P0002") {
          return jsonReply(409, { error: "Plan retry conflict" });
        }
        throw new Error("Plans unavailable");
      }
      const raw = await response.json();
      if (!raw || !Array.isArray(raw.notes) || raw.notes.length > 100) {
        throw new Error("Invalid notes");
      }
      const own = raw.own === null ? null : note(raw.own);
      const notes = raw.notes.map(note);
      if (
        (own && own.author_id !== identity.userID) || notes.some((n: Note) =>
          n.author_id === identity.userID
        ) ||
        new Set(notes.map((n: Note) => n.author_id)).size !== notes.length
      ) throw new Error("Invalid owner");
      // The RPC already authorized these peers. Only the verified caller may be
      // signed without an active plan, so their avatar can open the composer.
      const people = [
        ...new Set([identity.userID, ...notes.map((n: Note) => n.author_id)]),
      ];
      const urls = new Map<string, string>();
      const headers = {
        apikey: config.adminKey,
        Authorization: `Bearer ${config.adminKey}`,
        "Content-Type": "application/json",
      };
      // The existing metadata RPC accepts at most 70 people per batch.
      for (let start = 0; start < people.length; start += 70) {
        const batch = await signProfilePhotos(
          people.slice(start, start + 70).map((id) => ({ id })),
          config.projectURL,
          headers,
          send,
          { mainPhotoOnly: true, allowMissingMainPhotoFor: identity.userID },
        );
        for (const [path, url] of batch) urls.set(path, url);
      }
      const present = (n: Note) => ({
        ...n,
        photo_url: urls.get(`${n.author_id}/profile.jpg`) ?? null,
      });
      return jsonReply(200, {
        own: own ? present(own) : null,
        own_photo_url: urls.get(`${identity.userID}/profile.jpg`) ?? null,
        notes: notes.map(present),
      });
    } catch {
      return jsonReply(503, {
        error: "Plans unavailable. Please try again.",
      });
    }
  };
}
