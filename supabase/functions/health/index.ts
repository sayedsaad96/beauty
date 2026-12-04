Deno.serve((request) => {
  if (request.method !== "GET") {
    return new Response(null, { status: 405, headers: { Allow: "GET" } });
  }
  return Response.json({ ok: true, version: "1.0.0" });
});
