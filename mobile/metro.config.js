// Metro only watches the project folder (and real workspace packages) by
// default. @localevents/shared is linked with `link:`, so it is added here;
// without it Metro can't see the package's source files.
const path = require("node:path");
const { getDefaultConfig } = require("expo/metro-config");

const config = getDefaultConfig(__dirname);
const sharedRoot = path.resolve(__dirname, "../packages/shared");

config.watchFolders = [...(config.watchFolders ?? []), sharedRoot];
// The shared package has no runtime dependencies; resolve anything it might
// import from the app's own node_modules so there is one copy of each module.
config.resolver.nodeModulesPaths = [path.resolve(__dirname, "node_modules")];

module.exports = config;
