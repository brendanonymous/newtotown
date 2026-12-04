import { createInviteNotesHandler } from "./handler.ts";
Deno.serve(createInviteNotesHandler({
  projectURL: Deno.env.get("SUPABASE_URL")!,
  publicKey: Deno.env.get("SUPABASE_ANON_KEY")!,
  adminKey: Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
}));
