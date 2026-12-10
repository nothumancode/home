// tsserver plugin: type information for self-contained Bun scripts.
//
// Bun auto-installs packages at run time when neither the script's directory nor
// any parent holds a node_modules directory, so TypeScript finds nothing to
// resolve the script's imports against. For such files this plugin retries the
// bare imports TypeScript could not resolve from a shadow project
// ($NVIM_BUN_SCRIPTS_DIR) that Neovim fills with `bun add` (see bun.lua), and
// adds that project's @types (Bun's globals) to the inferred project.
"use strict";

const fs = require("fs");
const path = require("path");

function init({ typescript: ts }) {
  function create(info) {
    const shadow = process.env.NVIM_BUN_SCRIPTS_DIR;
    const project = info.project;
    if (!shadow || project.projectKind !== ts.server.ProjectKind.Inferred) {
      return info.languageService;
    }

    const host = info.languageServiceHost;
    // Resolving from a file inside the shadow project makes TypeScript walk its
    // node_modules exactly as it would for a normal project.
    const anchor = path.join(shadow, "index.ts");
    const typeRoots = [path.join(shadow, "node_modules", "@types")];

    // Mirror Bun's rule: no node_modules (or package.json) here or in any parent.
    const scriptDirs = new Map();
    function isScriptDir(dir) {
      let result = scriptDirs.get(dir);
      if (result === undefined) {
        const parent = path.dirname(dir);
        result =
          !fs.existsSync(path.join(dir, "node_modules")) &&
          !fs.existsSync(path.join(dir, "package.json")) &&
          (parent === dir || isScriptDir(parent));
        scriptDirs.set(dir, result);
      }
      return result;
    }

    // "zod", "zod@3", "zod/v4", "@scope/pkg@1.2/sub" -> package name plus subpath,
    // without the version Bun allows in auto-install imports.
    function bareSpecifier(spec) {
      if (/^[./]/.test(spec) || spec.includes(":")) return undefined;
      const m = /^((?:@[^/@]+\/)?[^/@]+)(?:@[^/]*)?(\/.*)?$/.exec(spec);
      return m ? m[1] + (m[2] || "") : undefined;
    }

    const resolveLiterals = host.resolveModuleNameLiterals;
    if (resolveLiterals) {
      host.resolveModuleNameLiterals = function (literals, containingFile, redirectedReference, options, ...rest) {
        const results = resolveLiterals.call(this, literals, containingFile, redirectedReference, options, ...rest);
        if (!isScriptDir(path.dirname(containingFile))) return results;
        return results.map((result, i) => {
          if (result.resolvedModule) return result;
          const name = bareSpecifier(literals[i].text);
          if (!name) return result;
          const fallback = ts.resolveModuleName(name, anchor, options, ts.sys);
          return fallback.resolvedModule ? fallback : result;
        });
      };
    }

    const getSettings = host.getCompilationSettings;
    let cachedIn;
    let cachedScripts;
    let cachedOut;
    host.getCompilationSettings = function () {
      const options = getSettings.call(this);
      const scripts = project.getRootFiles().some((file) => isScriptDir(path.dirname(file)));
      if (options !== cachedIn || scripts !== cachedScripts) {
        cachedIn = options;
        cachedScripts = scripts;
        cachedOut = scripts ? { ...options, typeRoots } : options;
      }
      return cachedOut;
    };

    return info.languageService;
  }

  return { create };
}

module.exports = init;
