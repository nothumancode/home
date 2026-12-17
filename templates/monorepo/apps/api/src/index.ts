Bun.serve({
  hostname: "127.0.0.1",
  port: Number(process.env.PORT ?? 3001),
  fetch: () => new Response(null, { status: 404 }),
});
