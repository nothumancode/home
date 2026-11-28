// One container per sandbox name, driven over HTTP by ../home.py:
//   POST /s/<name>/run       {argv, env, snapshot?}  run a command, starting the container
//                            (from a snapshot when given) if it is not running
//   POST /s/<name>/snapshot  save the container's disk; returns {id, size}
//   POST /s/<name>/destroy   stop the container and discard its disk
// Every request needs `Authorization: Bearer <ADMIN_TOKEN>`: workers.dev URLs are public.
import { DurableObject } from "cloudflare:workers";

// Cloudflare's Debian image: no Docker build needed. bootstrap.sh installs the rest.
const IMAGE = "cloudflare/debian-trixie";
// 4 vCPUs, 12 GiB memory, 20 GB disk: the agent profile needs about 4 GB of disk.
const INSTANCE = "standard-4";
const IDLE_MS = 30 * 60 * 1000;

export class HomeSandbox extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    // The timeout does not survive a restart of the Durable Object.
    if (ctx.container?.running) {
      ctx.blockConcurrencyWhile(() => ctx.container.setInactivityTimeout(IDLE_MS));
    }
  }

  async run({ argv, env = {}, snapshot }) {
    const container = this.ctx.container;
    if (!container.running) {
      container.start({
        ...(snapshot ? { containerSnapshot: { id: snapshot } } : { image: IMAGE }),
        instance: INSTANCE,
        entrypoint: ["sleep", "infinity"],
        // Off by default; the binary cache, Doppler and the model APIs need it.
        enableInternet: true,
      });
      await container.setInactivityTimeout(IDLE_MS);
    }
    // exec passes no environment but PATH: HOME, USER and secrets come with each call.
    const process = await container.exec(argv, { env, stderr: "combined" });
    const output = await process.output();
    return { output: new TextDecoder().decode(output.stdout), exitCode: output.exitCode };
  }

  async snapshot() {
    const { id, size } = await this.ctx.container.snapshotContainer({ name: "home" });
    return { id, size };
  }

  async destroy() {
    if (this.ctx.container?.running) {
      await this.ctx.container.destroy();
    }
    return { destroyed: true };
  }
}

export default {
  async fetch(request, env) {
    if (!env.ADMIN_TOKEN || request.headers.get("authorization") !== `Bearer ${env.ADMIN_TOKEN}`) {
      return new Response("unauthorized", { status: 401 });
    }
    const match = new URL(request.url).pathname.match(/^\/s\/([a-z0-9-]{1,40})\/(run|snapshot|destroy)$/);
    if (!match || request.method !== "POST") {
      return new Response("not found", { status: 404 });
    }
    const sandbox = env.HOME_SANDBOX.getByName(match[1]);
    try {
      if (match[2] === "run") {
        return Response.json(await sandbox.run(await request.json()));
      }
      return Response.json(await (match[2] === "snapshot" ? sandbox.snapshot() : sandbox.destroy()));
    } catch (error) {
      return Response.json({ error: String(error?.stack || error) }, { status: 500 });
    }
  },
};
